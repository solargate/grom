package v1_test

import (
	"net/http"
	"testing"
	"time"

	"github.com/solargate/grom/internal/avatars"
	"github.com/solargate/grom/internal/config"
	"github.com/solargate/grom/internal/federation"
	"github.com/solargate/grom/internal/storage/keys"
)

func TestAuthRegisterLoginMe(t *testing.T) {
	ta := setupTestApp(t)

	w := ta.doJSON(t, http.MethodPost, "/api/v1/auth/register", map[string]string{
		"nickname": "alice",
		"name":     "Alice",
		"email":    "not-an-email",
		"password": "password12",
	}, "")
	expectStatus(t, w, http.StatusBadRequest)

	registered := ta.register(t, "alice", "alice@example.com", "password12")
	if registered["nickname"] != "alice" || registered["email"] != "alice@example.com" {
		t.Fatalf("unexpected register body: %#v", registered)
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/auth/register", map[string]string{
		"nickname": "alice2",
		"name":     "Alice",
		"email":    "alice@example.com",
		"password": "password12",
	}, "")
	expectStatus(t, w, http.StatusConflict)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/auth/login", map[string]string{
		"email":    "alice@example.com",
		"password": "wrong-password",
	}, "")
	expectStatus(t, w, http.StatusUnauthorized)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/auth/login", map[string]string{
		"email":    "missing@example.com",
		"password": "password12",
	}, "")
	expectStatus(t, w, http.StatusUnauthorized)

	token, _ := ta.login(t, "alice@example.com", "password12")
	w = ta.doJSON(t, http.MethodGet, "/api/v1/auth/me", nil, token)
	expectStatus(t, w, http.StatusOK)
	me := decodeObject(t, w)
	if me["nickname"] != "alice" || me["email"] != "alice@example.com" {
		t.Fatalf("unexpected me body: %#v", me)
	}
	if _, ok := me["last_equipment_by_sport"]; ok {
		t.Fatalf("auth/me must not expose last_equipment_by_sport: %#v", me)
	}
	if _, ok := me["last_sport_type"]; ok {
		t.Fatalf("auth/me must not expose last_sport_type: %#v", me)
	}
	if _, ok := registered["last_equipment_by_sport"]; ok {
		t.Fatalf("register must not expose last_equipment_by_sport: %#v", registered)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
	expectStatus(t, w, http.StatusOK)
	profile := decodeObject(t, w)
	if profile["total_workouts"] != float64(0) {
		t.Fatalf("empty profile total_workouts: %#v", profile)
	}
	if profile["last_sport_type"] != nil && profile["last_sport_type"] != "" {
		t.Fatalf("empty profile last_sport_type: %#v", profile)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/auth/me", nil, "")
	expectStatus(t, w, http.StatusUnauthorized)
}

func TestWorkoutCRUDAndList(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")
	checkTotal := func(want float64) {
		t.Helper()
		w := ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
		expectStatus(t, w, http.StatusOK)
		if got := decodeObject(t, w)["total_workouts"]; got != want {
			t.Fatalf("total_workouts = %v, want %v", got, want)
		}
	}

	w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":             "Morning run",
		"sport_type":       "Run",
		"start_date":       "2026-07-08T10:00:00Z",
		"duration_seconds": 3600,
		"distance":         5200,
	}, token)
	expectStatus(t, w, http.StatusCreated)
	checkTotal(1)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatal("expected workout id")
	}
	if created["name"] != "Morning run" || created["sport_type"] != "Run" {
		t.Fatalf("unexpected create body: %#v", created)
	}
	if created["duration_seconds"].(float64) != 3600 || created["distance"].(float64) != 5200 {
		t.Fatalf("unexpected metrics: %#v", created)
	}

	w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/"+id, map[string]any{
		"name":             "Evening run",
		"description":      "Updated",
		"sport_type":       "Run",
		"start_date":       "2026-07-09T18:00:00Z",
		"duration_seconds": 4000,
		"distance":         6000,
	}, token)
	expectStatus(t, w, http.StatusOK)
	updated := decodeObject(t, w)
	if updated["name"] != "Evening run" || updated["description"] != "Updated" {
		t.Fatalf("unexpected update body: %#v", updated)
	}
	if updated["duration_seconds"].(float64) != 4000 || updated["distance"].(float64) != 6000 {
		t.Fatalf("unexpected updated metrics: %#v", updated)
	}
	if updated["owner"] != "alice" {
		t.Fatalf("expected owner alice, got %#v", updated["owner"])
	}
	if updated["start_date"] != "2026-07-09T18:00:00Z" {
		t.Fatalf("unexpected start_date: %#v", updated["start_date"])
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own", nil, token)
	expectStatus(t, w, http.StatusOK)
	list, _, _ := decodeWorkoutPage(t, w)
	if len(list) != 1 || list[0]["id"] != id || list[0]["name"] != "Evening run" {
		t.Fatalf("unexpected list after update: %#v", list)
	}

	w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/missingid", map[string]any{
		"name":       "Nope",
		"sport_type": "Run",
		"start_date": "2026-07-09T18:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusNotFound)

	w = ta.doJSON(t, http.MethodDelete, "/api/v1/workouts/"+id, nil, token)
	expectStatus(t, w, http.StatusNoContent)
	checkTotal(0)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own", nil, token)
	expectStatus(t, w, http.StatusOK)
	if list, _, _ = decodeWorkoutPage(t, w); len(list) != 0 {
		t.Fatalf("expected empty list after delete, got %#v", list)
	}
}

func TestWorkoutMultipartTrack(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
		map[string]string{
			"name":       "GPX run",
			"sport_type": "Run",
			"start_date": "2026-07-08T10:00:00Z",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	if created["track"] == nil || created["track"] == "" {
		t.Fatalf("expected track filename, got %#v", created)
	}
	if created["has_map_preview"] != true {
		t.Fatalf("expected has_map_preview, got %#v", created)
	}
	if dist, _ := created["distance"].(float64); dist <= 0 {
		t.Fatalf("expected distance from GPX, got %#v", created["distance"])
	}
}

func TestWorkoutMultipartPreservesClientMetricsWithTrack(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
		map[string]string{
			"name":                   "Strava-like",
			"sport_type":             "Ride",
			"start_date":             "2026-07-08T10:00:00Z",
			"duration_seconds":       "3600",
			"duration_total_seconds": "3900",
			"distance":               "25000",
			"speed_max_kmh":          "36",
			"speed_avg_kmh":          "18",
			"elevation_gain":         "516",
			"elevation_low":          "10",
			"elevation_high":         "200",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatal("expected workout id")
	}
	if created["track"] == nil || created["track"] == "" {
		t.Fatalf("expected track, got %#v", created)
	}
	if created["distance"] != float64(25000) {
		t.Fatalf("distance = %#v, want 25000", created["distance"])
	}
	if created["duration_seconds"] != float64(3600) {
		t.Fatalf("duration_seconds = %#v, want 3600", created["duration_seconds"])
	}
	if created["duration_total_seconds"] != float64(3900) {
		t.Fatalf("duration_total_seconds = %#v, want 3900", created["duration_total_seconds"])
	}
	if created["speed_max_kmh"] != float64(36) {
		t.Fatalf("speed_max_kmh = %#v, want 36", created["speed_max_kmh"])
	}
	if created["speed_avg_kmh"] != float64(18) {
		t.Fatalf("speed_avg_kmh = %#v, want 18", created["speed_avg_kmh"])
	}
	if created["elevation_gain"] != float64(516) {
		t.Fatalf("elevation_gain = %#v, want 516", created["elevation_gain"])
	}

	stored, err := ta.app.Workouts.Get("alice", id)
	if err != nil {
		t.Fatalf("Get: %v", err)
	}
	if stored.ElevationLow == nil || *stored.ElevationLow != 10 {
		t.Fatalf("elevation_low = %v, want 10", stored.ElevationLow)
	}
	if stored.ElevationHigh == nil || *stored.ElevationHigh != 200 {
		t.Fatalf("elevation_high = %v, want 200", stored.ElevationHigh)
	}
}

func TestWorkoutMultipartAcceptsSensorSummaryWithoutTrack(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
		map[string]string{
			"name":             "Indoor strength",
			"sport_type":       "WeightTraining",
			"start_date":       "2026-07-08T10:00:00Z",
			"duration_seconds": "1800",
			"distance":         "0",
			"heart_rate_avg":   "120",
			"heart_rate_max":   "155",
			"cadence_avg":      "70",
			"cadence_max":      "90",
			"watts_avg":        "100",
			"watts_max":        "200",
			"calories":         "250",
		},
		nil,
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatal("expected workout id")
	}
	if created["heart_rate_avg"] != float64(120) {
		t.Fatalf("heart_rate_avg = %#v, want 120", created["heart_rate_avg"])
	}
	if created["heart_rate_max"] != float64(155) {
		t.Fatalf("heart_rate_max = %#v, want 155", created["heart_rate_max"])
	}
	if created["calories"] != float64(250) {
		t.Fatalf("calories = %#v, want 250", created["calories"])
	}
	if track, _ := created["track"].(string); track != "" {
		t.Fatalf("expected no track, got %q", track)
	}

	stored, err := ta.app.Workouts.Get("alice", id)
	if err != nil {
		t.Fatalf("Get: %v", err)
	}
	if stored.CadenceAvg == nil || *stored.CadenceAvg != 70 {
		t.Fatalf("cadence_avg = %v, want 70", stored.CadenceAvg)
	}
	if stored.CadenceMax == nil || *stored.CadenceMax != 90 {
		t.Fatalf("cadence_max = %v, want 90", stored.CadenceMax)
	}
	if stored.WattsAvg == nil || *stored.WattsAvg != 100 {
		t.Fatalf("watts_avg = %v, want 100", stored.WattsAvg)
	}
	if stored.WattsMax == nil || *stored.WattsMax != 200 {
		t.Fatalf("watts_max = %v, want 200", stored.WattsMax)
	}
}

func TestWorkoutMultipartPreservesClientHeartRateWithTrack(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
		map[string]string{
			"name":           "HR override",
			"sport_type":     "Run",
			"start_date":     "2026-07-08T10:00:00Z",
			"heart_rate_avg": "111",
			"heart_rate_max": "199",
			"calories":       "333",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	if created["heart_rate_avg"] != float64(111) {
		t.Fatalf("heart_rate_avg = %#v, want 111", created["heart_rate_avg"])
	}
	if created["heart_rate_max"] != float64(199) {
		t.Fatalf("heart_rate_max = %#v, want 199", created["heart_rate_max"])
	}
	if created["calories"] != float64(333) {
		t.Fatalf("calories = %#v, want 333", created["calories"])
	}
}

func TestWorkoutMultipartPreservesZeroElevationGain(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
		map[string]string{
			"name":           "Indoor",
			"sport_type":     "Ride",
			"start_date":     "2026-07-08T10:00:00Z",
			"distance":       "20000",
			"elevation_gain": "0",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	if created["elevation_gain"] != float64(0) {
		t.Fatalf("elevation_gain = %#v, want 0", created["elevation_gain"])
	}
	id, _ := created["id"].(string)
	stored, err := ta.app.Workouts.Get("alice", id)
	if err != nil {
		t.Fatalf("Get: %v", err)
	}
	if stored.ElevationGain == nil || *stored.ElevationGain != 0 {
		t.Fatalf("stored elevation_gain = %v, want 0", stored.ElevationGain)
	}
}

func TestSocialFollowAPI(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{
		"handle": "alice",
	}, token)
	expectStatus(t, w, http.StatusBadRequest)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{
		"handle": "bob",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	follow := decodeObject(t, w)
	followID, _ := follow["id"].(string)
	if followID == "" || follow["target_nickname"] != "bob" || follow["status"] != "active" {
		t.Fatalf("unexpected follow body: %#v", follow)
	}

	w = ta.doJSON(t, http.MethodDelete, "/api/v1/social/follow/"+followID, nil, token)
	expectStatus(t, w, http.StatusNoContent)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/social/following", nil, token)
	expectStatus(t, w, http.StatusOK)
	if following := decodeList(t, w); len(following) != 0 {
		t.Fatalf("expected empty following after unfollow, got %#v", following)
	}
}

func TestEquipmentDeleteCascades(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes",
		"name": "Trail shoes",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	eq := decodeObject(t, w)
	eqID, _ := eq["id"].(string)
	if eqID == "" {
		t.Fatal("expected equipment id")
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":          "Run with shoes",
		"sport_type":    "Run",
		"start_date":    "2026-07-08T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	equipment, _ := created["equipment"].([]any)
	if len(equipment) != 1 {
		t.Fatalf("expected equipment on workout, got %#v", created["equipment"])
	}

	w = ta.doJSON(t, http.MethodDelete, "/api/v1/equipment/"+eqID, nil, token)
	expectStatus(t, w, http.StatusNoContent)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own", nil, token)
	expectStatus(t, w, http.StatusOK)
	list, _, _ := decodeWorkoutPage(t, w)
	if len(list) != 1 {
		t.Fatalf("expected workout to remain, got %#v", list)
	}
	if eqList, ok := list[0]["equipment"].([]any); ok && len(eqList) != 0 {
		t.Fatalf("expected equipment cleared from workout, got %#v", list[0]["equipment"])
	}
	if list[0]["name"] != "Run with shoes" {
		t.Fatalf("workout fields should remain: %#v", list[0])
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/equipment", nil, token)
	expectStatus(t, w, http.StatusOK)
	if items := decodeList(t, w); len(items) != 0 {
		t.Fatalf("expected empty equipment list, got %#v", items)
	}
}

func TestParseTrackEndpoint(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts/parse-track", token, nil,
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusOK)
	parsed := decodeObject(t, w)
	if dist, _ := parsed["distance"].(float64); dist <= 0 {
		t.Fatalf("expected parsed distance, got %#v", parsed)
	}
	if _, ok := parsed["has_gps"]; !ok {
		t.Fatalf("expected has_gps field, got %#v", parsed)
	}
	if name, _ := parsed["name"].(string); name != "Test track" {
		t.Fatalf("expected name %q, got %#v", "Test track", parsed["name"])
	}
	if _, ok := parsed["sport_type"]; ok {
		t.Fatalf("sample GPX has no type; sport_type should be omitted, got %#v", parsed["sport_type"])
	}
}

func TestParseTrackEndpointSportType(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	typedGPX := []byte(`<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="grom-test">
  <trk>
    <name>Trail</name>
    <type>running</type>
    <trkseg>
      <trkpt lat="55.7558" lon="37.6173">
        <time>2026-07-06T08:40:00Z</time>
      </trkpt>
      <trkpt lat="55.7568" lon="37.6273">
        <time>2026-07-06T09:40:00Z</time>
      </trkpt>
    </trkseg>
  </trk>
</gpx>`)
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts/parse-track", token, nil,
		map[string][]filePart{
			"track": {{filename: "trail.gpx", data: typedGPX}},
		},
	)
	expectStatus(t, w, http.StatusOK)
	parsed := decodeObject(t, w)
	if sport, _ := parsed["sport_type"].(string); sport != "Run" {
		t.Fatalf("GPX sport_type = %#v, want Run", parsed["sport_type"])
	}

	fit := readTestdata(t, "tracks/1-ride.fit")
	w = ta.doMultipart(t, http.MethodPost, "/api/v1/workouts/parse-track", token, nil,
		map[string][]filePart{
			"track": {{filename: "1-ride.fit", data: fit}},
		},
	)
	expectStatus(t, w, http.StatusOK)
	parsed = decodeObject(t, w)
	if sport, _ := parsed["sport_type"].(string); sport != "Ride" {
		t.Fatalf("FIT sport_type = %#v, want Ride", parsed["sport_type"])
	}
}

func TestUserSearch(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodGet, "/api/v1/users/search?q=bob", nil, token)
	expectStatus(t, w, http.StatusOK)
	results := decodeList(t, w)
	if len(results) != 1 || results[0]["nickname"] != "bob" {
		t.Fatalf("unexpected search results: %#v", results)
	}
}

func TestListUsers(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "carol", "carol@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodGet, "/api/v1/users", nil, "")
	expectStatus(t, w, http.StatusUnauthorized)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/users", nil, token)
	expectStatus(t, w, http.StatusOK)
	results := decodeList(t, w)
	if len(results) != 2 {
		t.Fatalf("len = %d, want 2: %#v", len(results), results)
	}
	if results[0]["nickname"] != "bob" || results[1]["nickname"] != "carol" {
		t.Fatalf("want sorted bob, carol; got %#v", results)
	}
	for _, r := range results {
		if r["nickname"] == "alice" {
			t.Fatalf("current user should be excluded: %#v", results)
		}
		if r["is_local"] != true {
			t.Fatalf("expected is_local: %#v", r)
		}
	}
}

func TestWorkoutTrackACL(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", aliceToken,
		map[string]string{
			"name":       "Alice GPX",
			"sport_type": "Run",
			"start_date": "2026-07-08T10:00:00Z",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	id, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/track?owner=alice&format=gpx", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{"handle": "alice"}, bobToken)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/track?owner=alice&format=gpx", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/track?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusForbidden)
}

func TestGetWorkoutSpeed(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	gpx := readTestdata(t, "tracks/1-sample.gpx")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", aliceToken,
		map[string]string{
			"name":       "Alice GPX",
			"sport_type": "Run",
			"start_date": "2026-07-08T10:00:00Z",
		},
		map[string][]filePart{
			"track": {{filename: "sample.gpx", data: gpx}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if _, ok := created["speed_max_kmh"].(float64); !ok {
		t.Fatalf("expected speed_max_kmh on create: %#v", created)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/speed", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body := decodeObject(t, w)
	samples, _ := body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected speed samples from GPX, got %#v", body)
	}
	first, _ := samples[0].(map[string]any)
	if _, ok := first["speed_kmh"].(float64); !ok {
		t.Fatalf("expected speed_kmh in sample: %#v", first)
	}
	if _, ok := first["distance_m"].(float64); !ok {
		t.Fatalf("expected distance_m in sample: %#v", first)
	}
	if _, ok := first["t"].(string); !ok {
		t.Fatalf("expected t in sample: %#v", first)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/speed?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{"handle": "alice"}, bobToken)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/speed?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected followed workout speed samples, got %#v", body)
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":             "No track",
		"sport_type":       "Run",
		"start_date":       "2026-07-08T11:00:00Z",
		"duration_seconds": 600,
		"distance":         1000,
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	noTrackID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+noTrackID+"/speed", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) != 0 {
		t.Fatalf("expected empty samples without track, got %#v", body)
	}
}

func TestGetWorkoutHeartRate(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	fit := readTestdata(t, "tracks/1-ride.fit")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", aliceToken,
		map[string]string{
			"name":       "Alice FIT",
			"sport_type": "Ride",
			"start_date": "2026-07-08T10:00:00Z",
		},
		map[string][]filePart{
			"track": {{filename: "ride.fit", data: fit}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if _, ok := created["heart_rate_max"].(float64); !ok {
		t.Fatalf("expected heart_rate_max on create: %#v", created)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/heartrate", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body := decodeObject(t, w)
	samples, _ := body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected heart rate samples from FIT, got %#v", body)
	}
	first, _ := samples[0].(map[string]any)
	if _, ok := first["heart_rate_bpm"].(float64); !ok {
		t.Fatalf("expected heart_rate_bpm in sample: %#v", first)
	}
	if _, ok := first["t"].(string); !ok {
		t.Fatalf("expected t in sample: %#v", first)
	}
	if hasGPS, ok := body["has_gps"].(bool); !ok || !hasGPS {
		t.Fatalf("expected has_gps true for GPS FIT, got %#v", body["has_gps"])
	}
	if _, ok := first["distance_m"].(float64); !ok {
		t.Fatalf("expected distance_m in GPS sample: %#v", first)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/heartrate?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{"handle": "alice"}, bobToken)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/heartrate?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected followed workout heart rate samples, got %#v", body)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id, nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	detail := decodeObject(t, w)
	if _, ok := detail["heart_rate_avg"].(float64); !ok {
		t.Fatalf("expected heart_rate_avg on workout response: %#v", detail)
	}
	if _, ok := detail["heart_rate_max"].(float64); !ok {
		t.Fatalf("expected heart_rate_max on workout response: %#v", detail)
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":             "No track",
		"sport_type":       "Workout",
		"start_date":       "2026-07-08T11:00:00Z",
		"duration_seconds": 600,
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	noTrackID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+noTrackID+"/heartrate", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) != 0 {
		t.Fatalf("expected empty samples without track, got %#v", body)
	}
}

func TestGetWorkoutCadence(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	fit := readTestdata(t, "tracks/1-ride.fit")
	w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", aliceToken,
		map[string]string{
			"name":       "Alice cadence FIT",
			"sport_type": "Ride",
			"start_date": "2026-07-08T10:00:00Z",
		},
		map[string][]filePart{
			"track": {{filename: "ride.fit", data: fit}},
		},
	)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if _, ok := created["cadence_max"].(float64); !ok {
		t.Fatalf("expected cadence_max on create: %#v", created)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/cadence", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body := decodeObject(t, w)
	samples, _ := body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected cadence samples from FIT, got %#v", body)
	}
	first, _ := samples[0].(map[string]any)
	if _, ok := first["cadence"].(float64); !ok {
		t.Fatalf("expected cadence in sample: %#v", first)
	}
	if _, ok := first["t"].(string); !ok {
		t.Fatalf("expected t in sample: %#v", first)
	}
	if hasGPS, ok := body["has_gps"].(bool); !ok || !hasGPS {
		t.Fatalf("expected has_gps true for GPS FIT, got %#v", body["has_gps"])
	}
	if _, ok := first["distance_m"].(float64); !ok {
		t.Fatalf("expected distance_m in GPS sample: %#v", first)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/cadence?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{"handle": "alice"}, bobToken)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/cadence?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) < 2 {
		t.Fatalf("expected followed workout cadence samples, got %#v", body)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id, nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	detail := decodeObject(t, w)
	if _, ok := detail["cadence_avg"].(float64); !ok {
		t.Fatalf("expected cadence_avg on workout response: %#v", detail)
	}
	if _, ok := detail["cadence_max"].(float64); !ok {
		t.Fatalf("expected cadence_max on workout response: %#v", detail)
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":             "No track",
		"sport_type":       "Workout",
		"start_date":       "2026-07-08T11:00:00Z",
		"duration_seconds": 600,
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	noTrackID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+noTrackID+"/cadence", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	body = decodeObject(t, w)
	samples, _ = body["samples"].([]any)
	if len(samples) != 0 {
		t.Fatalf("expected empty samples without track, got %#v", body)
	}
}

func TestGetWorkout(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name":             "Solo run",
		"sport_type":       "Run",
		"start_date":       "2026-07-08T10:00:00Z",
		"duration_seconds": 1800,
		"distance":         5000,
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	id, _ := created["id"].(string)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id, nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	got := decodeObject(t, w)
	if got["id"] != id || got["name"] != "Solo run" || got["owner"] != "alice" {
		t.Fatalf("unexpected own workout: %#v", got)
	}
	author, _ := got["author"].(map[string]any)
	if author == nil || author["nickname"] != "alice" || author["is_local"] != true {
		t.Fatalf("unexpected author: %#v", got["author"])
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/social/follow", map[string]string{"handle": "alice"}, bobToken)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"?owner=alice", nil, bobToken)
	expectStatus(t, w, http.StatusOK)
	got = decodeObject(t, w)
	if got["id"] != id || got["owner"] != "alice" || got["name"] != "Solo run" {
		t.Fatalf("unexpected followed workout: %#v", got)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/missingid", nil, aliceToken)
	expectStatus(t, w, http.StatusNotFound)
}

func TestAvatarUploadAPI(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	pngData := readTestdata(t, "images/avatar-square.png")
	w := ta.doMultipart(t, http.MethodPut, "/api/v1/auth/me/avatar", token, nil,
		map[string][]filePart{
			"avatar": {{filename: "avatar.png", data: pngData}},
		},
	)
	expectStatus(t, w, http.StatusOK)
	user := decodeObject(t, w)
	if user["has_avatar"] != true {
		t.Fatalf("expected has_avatar after upload: %#v", user)
	}
	avatarURL, _ := user["avatar_url"].(string)
	if avatarURL == "" {
		t.Fatalf("expected avatar_url: %#v", user)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/users/alice/avatar", nil, token)
	expectStatus(t, w, http.StatusOK)
	if ct := w.Header().Get("Content-Type"); ct != "image/webp" {
		t.Fatalf("avatar content-type = %q", ct)
	}
	if len(w.Body.Bytes()) == 0 {
		t.Fatal("expected avatar bytes")
	}

	bad := readTestdata(t, "images/avatar-nonsquare.png")
	w = ta.doMultipart(t, http.MethodPut, "/api/v1/auth/me/avatar", token, nil,
		map[string][]filePart{
			"avatar": {{filename: "bad.png", data: bad}},
		},
	)
	expectStatus(t, w, http.StatusBadRequest)
}

func TestListWorkoutsPagination(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	start := time.Date(2026, 7, 8, 12, 0, 0, 0, time.UTC)
	for i := 0; i < 5; i++ {
		w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
			"name":       "Run",
			"sport_type": "Run",
			"start_date": start.Add(-time.Duration(i) * time.Hour).Format(time.RFC3339),
		}, token)
		expectStatus(t, w, http.StatusCreated)
	}

	w := ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=2", nil, token)
	expectStatus(t, w, http.StatusOK)
	items, cursor, hasMore := decodeWorkoutPage(t, w)
	if len(items) != 2 || !hasMore || cursor == "" {
		t.Fatalf("page1 items=%d hasMore=%v cursor=%q", len(items), hasMore, cursor)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=2&cursor="+cursor, nil, token)
	expectStatus(t, w, http.StatusOK)
	items2, cursor2, hasMore2 := decodeWorkoutPage(t, w)
	if len(items2) != 2 || !hasMore2 || cursor2 == "" {
		t.Fatalf("page2 items=%d hasMore=%v cursor=%q", len(items2), hasMore2, cursor2)
	}
	if items2[0]["id"] == items[0]["id"] || items2[0]["id"] == items[1]["id"] {
		t.Fatalf("pages overlap: %#v %#v", items, items2)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=2&cursor="+cursor2, nil, token)
	expectStatus(t, w, http.StatusOK)
	items3, _, hasMore3 := decodeWorkoutPage(t, w)
	if len(items3) != 1 || hasMore3 {
		t.Fatalf("page3 items=%d hasMore=%v", len(items3), hasMore3)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&cursor=not-a-valid-cursor", nil, token)
	expectStatus(t, w, http.StatusBadRequest)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=0", nil, token)
	expectStatus(t, w, http.StatusBadRequest)

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=999", nil, token)
	expectStatus(t, w, http.StatusOK)
	clamped, _, _ := decodeWorkoutPage(t, w)
	if len(clamped) > 100 {
		t.Fatalf("expected clamped page size, got %d", len(clamped))
	}
}

func TestListWorkoutsSportTypesFilter(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	start := time.Date(2026, 7, 8, 12, 0, 0, 0, time.UTC)
	for i, sport := range []string{"Run", "Ride", "Walk", "Ride", "Run"} {
		w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
			"name":       sport,
			"sport_type": sport,
			"start_date": start.Add(-time.Duration(i) * time.Hour).Format(time.RFC3339),
		}, token)
		expectStatus(t, w, http.StatusCreated)
	}

	w := ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&sport_types=Run,Walk&limit=2", nil, token)
	expectStatus(t, w, http.StatusOK)
	items, cursor, hasMore := decodeWorkoutPage(t, w)
	if len(items) != 2 || !hasMore || cursor == "" {
		t.Fatalf("page1 items=%d hasMore=%v cursor=%q", len(items), hasMore, cursor)
	}
	if items[0]["sport_type"] != "Run" || items[1]["sport_type"] != "Walk" {
		t.Fatalf("unexpected sports: %#v", items)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&sport_types=Run,Walk&limit=2&cursor="+cursor, nil, token)
	expectStatus(t, w, http.StatusOK)
	items2, _, hasMore2 := decodeWorkoutPage(t, w)
	if len(items2) != 1 || hasMore2 {
		t.Fatalf("page2 items=%d hasMore=%v", len(items2), hasMore2)
	}
	if items2[0]["sport_type"] != "Run" {
		t.Fatalf("expected last Run, got %#v", items2[0])
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&sport_types=", nil, token)
	expectStatus(t, w, http.StatusOK)
	empty, _, emptyMore := decodeWorkoutPage(t, w)
	if len(empty) != 0 || emptyMore {
		t.Fatalf("empty filter: items=%d hasMore=%v", len(empty), emptyMore)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&sport_types=NotARealSport,AlsoFake", nil, token)
	expectStatus(t, w, http.StatusOK)
	junk, _, junkMore := decodeWorkoutPage(t, w)
	if len(junk) != 0 || junkMore {
		t.Fatalf("unknown types: items=%d hasMore=%v", len(junk), junkMore)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=feed&sport_types=Run", nil, token)
	expectStatus(t, w, http.StatusBadRequest)
}

func TestWorkoutChartsAcrossStorageDrivers(t *testing.T) {
	for _, driver := range []config.StorageDriver{config.StorageDriverFile, config.StorageDriverBBolt} {
		t.Run(string(driver), func(t *testing.T) {
			ta := setupTestAppWithDriver(t, driver)
			ta.register(t, "alice", "alice@example.com", "password12")
			token, _ := ta.login(t, "alice@example.com", "password12")

			gpx := readTestdata(t, "tracks/1-sample.gpx")
			w := ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
				map[string]string{
					"name":       "Chart run",
					"sport_type": "Run",
					"start_date": "2026-07-08T10:00:47Z",
				},
				map[string][]filePart{
					"track": {{filename: "sample.gpx", data: gpx}},
				},
			)
			expectStatus(t, w, http.StatusCreated)
			created := decodeObject(t, w)
			id, _ := created["id"].(string)

			w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/speed", nil, token)
			expectStatus(t, w, http.StatusOK)
			body := decodeObject(t, w)
			samples, _ := body["samples"].([]any)
			if len(samples) < 2 {
				t.Fatalf("speed samples: %#v", body)
			}

			w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/"+id, map[string]any{
				"name":       "Chart run renamed",
				"sport_type": "Run",
				"start_date": "2026-07-09T10:00:47Z",
			}, token)
			expectStatus(t, w, http.StatusOK)

			w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+id+"/speed", nil, token)
			expectStatus(t, w, http.StatusOK)
			body = decodeObject(t, w)
			samples, _ = body["samples"].([]any)
			if len(samples) < 2 {
				t.Fatalf("speed samples after rename: %#v", body)
			}

			fit := readTestdata(t, "tracks/1-ride.fit")
			w = ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
				map[string]string{
					"name":       "Chart ride",
					"sport_type": "Ride",
					"start_date": "2026-07-10T10:00:00Z",
				},
				map[string][]filePart{
					"track": {{filename: "ride.fit", data: fit}},
				},
			)
			expectStatus(t, w, http.StatusCreated)
			rideID, _ := decodeObject(t, w)["id"].(string)
			w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts/"+rideID+"/heartrate", nil, token)
			expectStatus(t, w, http.StatusOK)
			hrBody := decodeObject(t, w)
			hrSamples, _ := hrBody["samples"].([]any)
			if len(hrSamples) < 2 {
				t.Fatalf("hr samples: %#v", hrBody)
			}
		})
	}
}

func TestAuthShortPasswordAndDuplicateNickname(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/auth/register", map[string]string{
		"nickname": "bob",
		"name":     "Bob",
		"email":    "bob@example.com",
		"password": "short",
	}, "")
	expectStatus(t, w, http.StatusBadRequest)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/auth/register", map[string]string{
		"nickname": "alice",
		"name":     "Other",
		"email":    "other@example.com",
		"password": "password12",
	}, "")
	expectStatus(t, w, http.StatusConflict)
}

func TestWorkoutUpdateEquipmentDistanceAndForeignACL(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	ta.register(t, "bob", "bob@example.com", "password12")
	aliceToken, _ := ta.login(t, "alice@example.com", "password12")
	bobToken, _ := ta.login(t, "bob@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes", "name": "Road",
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	eqID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Run", "sport_type": "Run", "start_date": "2026-07-08T10:00:00Z",
		"duration_seconds": 1800, "distance": 5000, "equipment_ids": []string{eqID},
	}, aliceToken)
	expectStatus(t, w, http.StatusCreated)
	id, _ := decodeObject(t, w)["id"].(string)

	if err := ta.app.EquipmentDistance.RecalculateForIDs("alice", []string{eqID}); err != nil {
		t.Fatal(err)
	}
	w = ta.doJSON(t, http.MethodGet, "/api/v1/equipment", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	items := decodeList(t, w)
	if len(items) != 1 || items[0]["distance"].(float64) != 5000 {
		t.Fatalf("equipment distance after create: %#v", items)
	}

	w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/"+id, map[string]any{
		"name": "Run", "sport_type": "Run", "start_date": "2026-07-08T10:00:00Z",
		"duration_seconds": 1800, "distance": 7500, "equipment_ids": []string{eqID},
	}, aliceToken)
	expectStatus(t, w, http.StatusOK)
	if err := ta.app.EquipmentDistance.RecalculateForIDs("alice", []string{eqID}); err != nil {
		t.Fatal(err)
	}
	w = ta.doJSON(t, http.MethodGet, "/api/v1/equipment", nil, aliceToken)
	expectStatus(t, w, http.StatusOK)
	items = decodeList(t, w)
	if items[0]["distance"].(float64) != 7500 {
		t.Fatalf("equipment distance after update: %#v", items)
	}

	w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/"+id, map[string]any{
		"name": "Nope", "sport_type": "Run", "start_date": "2026-07-08T10:00:00Z",
	}, bobToken)
	expectStatus(t, w, http.StatusNotFound)
}

func TestCreateWorkoutCopiesEquipmentFromPreviousSameSport(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes",
		"name": "Road shoes",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	eqID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Earlier run", "sport_type": "Run", "start_date": "2026-07-01T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Ride with bike", "sport_type": "Ride", "start_date": "2026-07-08T10:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	ride := decodeObject(t, w)
	if eqList, ok := ride["equipment"].([]any); ok && len(eqList) != 0 {
		t.Fatalf("Ride should not copy Run equipment, got %#v", ride["equipment"])
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Later run", "sport_type": "Run", "start_date": "2026-07-09T10:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	equipment, _ := created["equipment"].([]any)
	if len(equipment) != 1 {
		t.Fatalf("expected equipment copied from previous Run, got %#v", created["equipment"])
	}
	item, _ := equipment[0].(map[string]any)
	if item["id"] != eqID {
		t.Fatalf("unexpected equipment: %#v", item)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
	expectStatus(t, w, http.StatusOK)
	profile := decodeObject(t, w)
	lastBySport, _ := profile["last_equipment_by_sport"].(map[string]any)
	runIDs, _ := lastBySport["Run"].([]any)
	if len(runIDs) != 1 || runIDs[0] != eqID {
		t.Fatalf("expected last_equipment_by_sport Run updated, got %#v", lastBySport)
	}
}

func TestCreateWorkoutExplicitEmptyEquipmentSkipsDefault(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes",
		"name": "Road shoes",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	eqID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Earlier run", "sport_type": "Run", "start_date": "2026-07-01T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Barefoot", "sport_type": "Run", "start_date": "2026-07-09T10:00:00Z",
		"equipment_ids": []string{},
	}, token)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	if eqList, ok := created["equipment"].([]any); ok && len(eqList) != 0 {
		t.Fatalf("explicit empty equipment_ids should not copy previous, got %#v", created["equipment"])
	}

	w = ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token, map[string]string{
		"name": "Barefoot multipart", "sport_type": "Run", "start_date": "2026-07-10T10:00:00Z",
		"duration_seconds": "600", "distance": "1000",
		"equipment_ids": "[]",
	}, nil)
	expectStatus(t, w, http.StatusCreated)
	created = decodeObject(t, w)
	if eqList, ok := created["equipment"].([]any); ok && len(eqList) != 0 {
		t.Fatalf("multipart explicit [] should not copy previous, got %#v", created["equipment"])
	}
}

func TestProfileLastSportTypeTracksNewestByStartDate(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, user := ta.login(t, "alice@example.com", "password12")
	userID, _ := user["id"].(string)
	nickname, _ := user["nickname"].(string)

	w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Older ride", "sport_type": "Ride", "start_date": "2026-07-01T10:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Newer run", "sport_type": "Run", "start_date": "2026-07-10T10:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusCreated)

	if err := ta.app.RefreshLastSportType(nickname, userID); err != nil {
		t.Fatalf("RefreshLastSportType: %v", err)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
	expectStatus(t, w, http.StatusOK)
	profile := decodeObject(t, w)
	if profile["last_sport_type"] != "Run" {
		t.Fatalf("expected last_sport_type Run, got %#v", profile["last_sport_type"])
	}

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Imported old walk", "sport_type": "Walk", "start_date": "2026-06-01T10:00:00Z",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	if err := ta.app.RefreshLastSportType(nickname, userID); err != nil {
		t.Fatalf("RefreshLastSportType: %v", err)
	}
	w = ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
	expectStatus(t, w, http.StatusOK)
	profile = decodeObject(t, w)
	if profile["last_sport_type"] != "Run" {
		t.Fatalf("older import must not win, got %#v", profile["last_sport_type"])
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/workouts?scope=own&limit=20", nil, token)
	expectStatus(t, w, http.StatusOK)
	items, _, _ := decodeWorkoutPage(t, w)
	var newerID string
	for _, item := range items {
		if item["name"] == "Newer run" {
			newerID, _ = item["id"].(string)
			break
		}
	}
	if newerID == "" {
		t.Fatal("expected newer run in list")
	}
	w = ta.doJSON(t, http.MethodDelete, "/api/v1/workouts/"+newerID, nil, token)
	expectStatus(t, w, http.StatusNoContent)
	if err := ta.app.RefreshLastSportType(nickname, userID); err != nil {
		t.Fatalf("RefreshLastSportType after delete: %v", err)
	}
	w = ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
	expectStatus(t, w, http.StatusOK)
	profile = decodeObject(t, w)
	if profile["last_sport_type"] != "Ride" {
		t.Fatalf("after deleting newest, expected Ride, got %#v", profile["last_sport_type"])
	}
}

func TestProfileUsedSportTypesRecencyAndPrune(t *testing.T) {
	for _, driver := range []config.StorageDriver{config.StorageDriverFile, config.StorageDriverBBolt} {
		t.Run(string(driver), func(t *testing.T) {
			ta := setupTestAppWithDriver(t, driver)
			ta.register(t, "alice", "alice@example.com", "password12")
			token, _ := ta.login(t, "alice@example.com", "password12")

			assertSports := func(want ...string) {
				t.Helper()
				w := ta.doJSON(t, http.MethodGet, "/api/v1/profile", nil, token)
				expectStatus(t, w, http.StatusOK)
				assertUsedSportTypes(t, decodeObject(t, w), want)
				w = ta.doJSON(t, http.MethodGet, "/api/v1/users/alice/weekly-stats", nil, token)
				expectStatus(t, w, http.StatusOK)
				assertUsedSportTypes(t, decodeObject(t, w), want)
			}
			body := func(name, sport, date string) map[string]string {
				return map[string]string{"name": name, "sport_type": sport, "start_date": date}
			}
			run := body("Run one", "Run", "2026-07-09T10:00:00Z")
			w := ta.doJSON(t, http.MethodPost, "/api/v1/workouts", run, token)
			expectStatus(t, w, http.StatusCreated)
			runPath := "/api/v1/workouts/" + decodeObject(t, w)["id"].(string)
			assertSports("Run")

			w = ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token,
				body("Imported ride", "Ride", "2026-07-06T08:40:00Z"),
				map[string][]filePart{
					"track": {{filename: "sample.gpx", data: readTestdata(t, "tracks/1-sample.gpx")}},
				})
			expectStatus(t, w, http.StatusCreated)
			ridePath := "/api/v1/workouts/" + decodeObject(t, w)["id"].(string)
			assertSports("Ride", "Run")

			run["name"] = "Run renamed"
			expectStatus(t, ta.doJSON(t, http.MethodPut, runPath, run, token), http.StatusOK)
			assertSports("Run", "Ride")

			w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts",
				body("Another run", "Run", "2026-07-10T10:00:00Z"), token)
			expectStatus(t, w, http.StatusCreated)
			secondRunPath := "/api/v1/workouts/" + decodeObject(t, w)["id"].(string)

			run["sport_type"] = "Walk"
			expectStatus(t, ta.doJSON(t, http.MethodPut, runPath, run, token), http.StatusOK)
			assertSports("Walk", "Run", "Ride")

			expectStatus(t, ta.doJSON(t, http.MethodPut, secondRunPath,
				body("Walking now", "Walk", "2026-07-10T10:00:00Z"), token), http.StatusOK)
			assertSports("Walk", "Ride")

			alice, err := ta.app.Users.FindByNickname("alice")
			if err != nil {
				t.Fatal(err)
			}
			profile, err := ta.app.Users.GetProfile(alice.ID)
			if err != nil {
				t.Fatal(err)
			}
			profile.UsedSportTypes = []string{"Walk", "Run", "Walk"}
			if err := ta.app.Users.PutProfile(alice.ID, *profile); err != nil {
				t.Fatal(err)
			}
			assertSports("Walk", "Ride")

			expectStatus(t, ta.doJSON(t, http.MethodDelete, ridePath, nil, token), http.StatusNoContent)
			assertSports("Walk")

			expectStatus(t, ta.doJSON(t, http.MethodDelete, "/api/v1/workouts",
				map[string]string{"password": "password12"}, token), http.StatusNoContent)
			assertSports()
		})
	}
}

func assertUsedSportTypes(t *testing.T, profile map[string]any, want []string) {
	t.Helper()
	raw, _ := profile["used_sport_types"].([]any)
	got := make([]string, 0, len(raw))
	for _, v := range raw {
		s, _ := v.(string)
		got = append(got, s)
	}
	if len(got) != len(want) {
		t.Fatalf("used_sport_types %#v, want %#v", got, want)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("used_sport_types %#v, want %#v", got, want)
		}
	}
}

func TestCreateWorkoutMultipartOmitsEquipmentUsesDefault(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes",
		"name": "Trail shoes",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	eqID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Earlier run", "sport_type": "Run", "start_date": "2026-07-01T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doMultipart(t, http.MethodPost, "/api/v1/workouts", token, map[string]string{
		"name": "Imported run", "sport_type": "Run", "start_date": "2026-07-11T10:00:00Z",
		"duration_seconds": "1800", "distance": "5000",
	}, nil)
	expectStatus(t, w, http.StatusCreated)
	created := decodeObject(t, w)
	equipment, _ := created["equipment"].([]any)
	if len(equipment) != 1 {
		t.Fatalf("multipart omit should copy previous equipment, got %#v", created["equipment"])
	}
	item, _ := equipment[0].(map[string]any)
	if item["id"] != eqID {
		t.Fatalf("unexpected equipment: %#v", item)
	}
}

func TestUpdateWorkoutDoesNotCopyPreviousEquipment(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	w := ta.doJSON(t, http.MethodPost, "/api/v1/equipment", map[string]any{
		"type": "shoes",
		"name": "Road shoes",
	}, token)
	expectStatus(t, w, http.StatusCreated)
	eqID, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Earlier run", "sport_type": "Run", "start_date": "2026-07-01T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)

	w = ta.doJSON(t, http.MethodPost, "/api/v1/workouts", map[string]any{
		"name": "Later run", "sport_type": "Run", "start_date": "2026-07-09T10:00:00Z",
		"equipment_ids": []string{eqID},
	}, token)
	expectStatus(t, w, http.StatusCreated)
	id, _ := decodeObject(t, w)["id"].(string)

	w = ta.doJSON(t, http.MethodPut, "/api/v1/workouts/"+id, map[string]any{
		"name": "Later run", "sport_type": "Run", "start_date": "2026-07-09T10:00:00Z",
		"equipment_ids": []string{},
	}, token)
	expectStatus(t, w, http.StatusOK)
	updated := decodeObject(t, w)
	if eqList, ok := updated["equipment"].([]any); ok && len(eqList) != 0 {
		t.Fatalf("update with empty equipment_ids should clear, got %#v", updated["equipment"])
	}
}

func TestFederatedAuthorAvatarAPI(t *testing.T) {
	ta := setupTestApp(t)
	ta.register(t, "alice", "alice@example.com", "password12")
	token, _ := ta.login(t, "alice@example.com", "password12")

	ownerKey := federation.OwnerKeyFromHandle("bob@remote.test")
	key := keys.FederatedInboxAvatar("alice", ownerKey)
	png := readTestdata(t, "images/avatar-square.png")
	if err := avatars.SaveKey(ta.app.Blobs, key, png); err != nil {
		t.Fatal(err)
	}

	w := ta.doJSON(t, http.MethodGet, "/api/v1/federation/authors/"+ownerKey+"/avatar", nil, token)
	expectStatus(t, w, http.StatusOK)
	if ct := w.Header().Get("Content-Type"); ct != "image/webp" {
		t.Fatalf("content-type = %q", ct)
	}

	w = ta.doJSON(t, http.MethodGet, "/api/v1/federation/authors/missing_key/avatar", nil, token)
	expectStatus(t, w, http.StatusNotFound)
}
