package v1_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"net/url"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/solargate/grom/internal/auth/pat"
	"github.com/solargate/grom/internal/config"
	"github.com/solargate/grom/internal/federation"
	"github.com/solargate/grom/internal/users"
)

func TestUserWeeklyStatsBothStorageDrivers(t *testing.T) {
	for _, driver := range []config.StorageDriver{config.StorageDriverFile, config.StorageDriverBBolt} {
		t.Run(string(driver), func(t *testing.T) {
			ta := setupTestAppWithDriver(t, driver)
			ta.register(t, "alice", "alice@example.com", "password12")
			ta.register(t, "bob", "bob@example.com", "password12")
			aliceJWT, _ := ta.login(t, "alice@example.com", "password12")
			bobJWT, _ := ta.login(t, "bob@example.com", "password12")
			bobPAT, _ := createPAT(t, ta, bobJWT, "Reader", []string{pat.ScopeWorkoutsRead}, nil)
			statsPath := "/api/v1/users/alice/weekly-stats"
			expectStatus(t, ta.doJSON(t, http.MethodGet, statsPath, nil, ""), http.StatusUnauthorized)
			expectStatus(t, ta.doJSON(t, http.MethodGet, statsPath, nil, bobPAT), http.StatusUnauthorized)

			now := time.Now().UTC()
			get := func(token string) users.WeeklyWorkoutStats {
				t.Helper()
				w := ta.doJSON(t, http.MethodGet, statsPath, nil, token)
				expectStatus(t, w, http.StatusOK)
				return decodeWeeklyStats(t, w)
			}
			current := func(stats users.WeeklyWorkoutStats) users.WorkoutWeekStats {
				return stats.Weeks[len(stats.Weeks)-1]
			}
			if week := current(get(bobJWT)); week.DurationSeconds != 0 {
				t.Fatalf("empty profile returned %+v", week)
			}

			workout := map[string]any{
				"name": "Imported run", "sport_type": "Run", "start_date": now.Format(time.RFC3339),
				"duration_seconds": 1800, "distance": 5000.5,
				"external_id": map[string]string{"name": "device-import", "id": "test"},
			}
			w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", workout, aliceJWT)
			expectStatus(t, w, http.StatusCreated)
			workoutPath := "/api/v1/workouts/" + decodeObject(t, w)["id"].(string)

			alice, err := ta.app.Users.FindByNickname("alice")
			if err != nil {
				t.Fatal(err)
			}
			profile, err := ta.app.Users.GetProfile(alice.ID)
			if err != nil {
				t.Fatal(err)
			}
			profile.Workouts = nil
			if err := ta.app.Users.PutProfile(alice.ID, *profile); err != nil {
				t.Fatal(err)
			}
			stats := get(bobJWT)
			week := current(stats)
			if week.DurationSeconds != 1800 || week.BySport["Run"].DistanceM != 5000.5 ||
				!reflect.DeepEqual(stats.UsedSportTypes, []string{"Run"}) {
				t.Fatalf("unexpected rebuilt totals: %+v", stats)
			}
			if self := get(aliceJWT); !reflect.DeepEqual(self, stats) {
				t.Fatalf("own profile returned different stats: %+v", self)
			}

			start := now.AddDate(0, 0, -7)
			workout["start_date"] = start.Format(time.RFC3339)
			workout["sport_type"] = "Ride"
			workout["duration_seconds"] = 900
			expectStatus(t, ta.doJSON(t, http.MethodPut, workoutPath, workout, aliceJWT), http.StatusOK)
			stats = get(bobJWT)
			if current(stats).DurationSeconds != 0 || stats.Weeks[10].BySport["Ride"].DurationSeconds != 900 {
				t.Fatalf("unexpected totals after edit: %+v", stats.Weeks)
			}
			expectStatus(t, ta.doJSON(t, http.MethodDelete, workoutPath, nil, aliceJWT), http.StatusNoContent)
			if week := get(bobJWT).Weeks[10]; week.DurationSeconds != 0 {
				t.Fatalf("unexpected totals after delete: %+v", week)
			}
		})
	}
}

func TestFederatedWeeklyStatsAuthorizedFetch(t *testing.T) {
	ta := setupFederationTestAppDefaultAF(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.installInstanceActorKey(t)

	actor := ta.signedInstanceGET(t, "/users/alice")
	expectStatus(t, actor, http.StatusOK)
	const path = "/users/alice/weekly-stats"
	if got := decodeObject(t, actor)[federation.WeeklyStatsActorField]; got != "https://localhost"+path {
		t.Fatalf("advertised endpoint = %v", got)
	}
	req := httptest.NewRequest(http.MethodGet, path, nil)
	req.Header.Set("Accept", "application/activity+json")
	w := httptest.NewRecorder()
	ta.router.ServeHTTP(w, req)
	expectStatus(t, w, http.StatusUnauthorized)

	w = ta.signedInstanceGET(t, path)
	expectStatus(t, w, http.StatusOK)
	decodeWeeklyStats(t, w)
}

func TestUserWeeklyStatsRemote(t *testing.T) {
	ta := setupFederationTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")
	key, err := federation.LoadOrCreateInstanceActorKey(ta.app.Blobs)
	if err != nil {
		t.Fatal(err)
	}
	resolver := federation.StaticKeyResolver{
		Keys: map[string]federation.StaticKey{
			key.KeyID: {Public: &key.Private.PublicKey, Owner: "https://localhost/actor"},
		},
	}
	const path = "/users/bob/weekly-stats"
	for _, tc := range []struct {
		name   string
		status int
	}{
		{"supported", http.StatusOK},
		{"no link", http.StatusNoContent},
		{"invalid payload", http.StatusBadGateway},
		{"foreign origin", http.StatusBadGateway},
		{"redirect", http.StatusBadGateway},
		{"timeout", http.StatusBadGateway},
	} {
		t.Run(tc.name, func(t *testing.T) {
			remote := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				base := "https://" + r.Host
				switch r.URL.Path {
				case "/.well-known/webfinger":
					_ = json.NewEncoder(w).Encode(map[string]any{
						"links": []map[string]string{{"rel": "self", "href": base + "/users/bob"}},
					})
				case "/users/bob":
					link := base + path
					if tc.name == "foreign origin" {
						link = "https://elsewhere.example" + path
					}
					actor := map[string]string{"id": base + "/users/bob"}
					if tc.name != "no link" {
						actor[federation.WeeklyStatsActorField] = link
					}
					_ = json.NewEncoder(w).Encode(actor)
				case path:
					if _, _, err := federation.AuthenticateRequest(r, nil, resolver); err != nil {
						t.Errorf("remote request signature: %v", err)
						w.WriteHeader(http.StatusUnauthorized)
						return
					}
					switch tc.name {
					case "invalid payload":
						_ = json.NewEncoder(w).Encode(map[string]any{"weeks": []any{}})
					case "redirect":
						http.Redirect(w, r, "/unexpected", http.StatusFound)
					case "timeout":
						<-r.Context().Done()
					default:
						history := users.WorkoutHistory{
							time.Now().UTC().Format(time.DateOnly): {{SportType: "Run", DurationSeconds: 600, DistanceM: 1234}},
						}
						profile := users.Profile{Workouts: &history, UsedSportTypes: []string{"Run"}}
						_ = json.NewEncoder(w).Encode(profile.WeeklyStats(time.Now()))
					}
				default:
					t.Errorf("unexpected remote request: %s", r.URL.Path)
					http.NotFound(w, r)
				}
			}))
			defer remote.Close()
			client := remote.Client()
			if tc.name == "timeout" {
				client.Timeout = time.Second
			}
			ta.app.SetFederationHTTPClient(client)
			handle := url.PathEscape("bob@" + strings.TrimPrefix(remote.URL, "https://"))
			w := ta.doJSON(t, http.MethodGet, "/api/v1/users/"+handle+"/weekly-stats", nil, token)
			expectStatus(t, w, tc.status)
			if tc.status == http.StatusOK {
				stats := decodeWeeklyStats(t, w)
				if week := stats.Weeks[11]; week.DurationSeconds != 600 || week.BySport["Run"].DistanceM != 1234 {
					t.Fatalf("unexpected remote statistics: %+v", week)
				}
			}
		})
	}
}

func decodeWeeklyStats(t *testing.T, w *httptest.ResponseRecorder) users.WeeklyWorkoutStats {
	t.Helper()
	var stats users.WeeklyWorkoutStats
	if err := json.Unmarshal(w.Body.Bytes(), &stats); err != nil {
		t.Fatal(err)
	}
	if err := stats.Validate(); err != nil {
		t.Fatal(err)
	}
	return stats
}
