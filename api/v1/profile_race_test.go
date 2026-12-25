package v1_test

import (
	"net/http"
	"slices"
	"sync"
	"testing"

	"github.com/solargate/grom/internal/config"
)

func TestProfileUsedSportTypesConcurrentSavesAndReads(t *testing.T) {
	for _, driver := range []config.StorageDriver{config.StorageDriverFile, config.StorageDriverBBolt} {
		t.Run(string(driver), func(t *testing.T) {
			ta := setupTestAppWithDriver(t, driver)
			ta.register(t, "alice", "alice@example.com", "password12")
			token, _ := ta.login(t, "alice@example.com", "password12")
			body := func(sport string) map[string]string {
				return map[string]string{
					"name": sport, "sport_type": sport, "start_date": "2026-08-01T10:00:00Z",
				}
			}
			save := func(sport string) string {
				t.Helper()
				w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", body(sport), token)
				expectStatus(t, w, http.StatusCreated)
				return "/api/v1/workouts/" + decodeObject(t, w)["id"].(string)
			}
			runPath := save("Run")
			swimPath := save("Swim")

			var wg sync.WaitGroup
			start := make(chan struct{})
			for range 12 {
				wg.Go(func() {
					<-start
					if w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", body("Ride"), token); w.Code != http.StatusCreated {
						t.Errorf("concurrent create = %d: %s", w.Code, w.Body)
					}
				})
				wg.Go(func() {
					<-start
					if w := ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token); w.Code != http.StatusOK {
						t.Errorf("concurrent profile read = %d: %s", w.Code, w.Body)
					}
				})
			}
			wg.Go(func() {
				<-start
				if w := ta.doJSON(t, http.MethodPut, runPath, body("Walk"), token); w.Code != http.StatusOK {
					t.Errorf("concurrent update = %d: %s", w.Code, w.Body)
				}
			})
			wg.Go(func() {
				<-start
				if w := ta.doJSON(t, http.MethodDelete, swimPath, nil, token); w.Code != http.StatusNoContent {
					t.Errorf("concurrent delete = %d: %s", w.Code, w.Body)
				}
			})
			close(start)
			wg.Wait()

			w := ta.doJSON(t, http.MethodGet, "/api/v1/users/alice/weekly-stats", nil, token)
			expectStatus(t, w, http.StatusOK)
			sports := decodeWeeklyStats(t, w).UsedSportTypes
			slices.Sort(sports)
			if !slices.Equal(sports, []string{"Ride", "Walk"}) {
				t.Fatalf("used sports = %v, want Ride and Walk", sports)
			}
		})
	}
}
