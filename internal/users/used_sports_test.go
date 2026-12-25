package users

import (
	"slices"
	"testing"
)

func TestReconcileUsedSports(t *testing.T) {
	history := WorkoutHistory{
		"2026-07-01": {{SportType: "Ride"}, {SportType: "WeightTraining"}, {SportType: "Hike"}},
		"2026-07-02": {{SportType: "Ride"}, {SportType: "Walk"}, {SportType: "Run"}},
	}
	total := 6
	profile := Profile{
		UsedSportTypes: []string{"WeightTraining", "Swim", "Ride", "Ride"},
		Workouts:       &history,
		TotalWorkouts:  &total,
	}

	want := []string{"WeightTraining", "Ride", "Run", "Walk", "Hike"}
	if !profile.ReconcileUsedSports("") || !slices.Equal(profile.UsedSportTypes, want) {
		t.Fatalf("repaired sports = %v, want %v", profile.UsedSportTypes, want)
	}
	want = []string{"Walk", "WeightTraining", "Ride", "Run", "Hike"}
	if !profile.ReconcileUsedSports("Walk") || !slices.Equal(profile.UsedSportTypes, want) {
		t.Fatalf("sports after save = %v, want %v", profile.UsedSportTypes, want)
	}
	if profile.ReconcileUsedSports("Walk") {
		t.Fatalf("unchanged order should not require a save")
	}
}
