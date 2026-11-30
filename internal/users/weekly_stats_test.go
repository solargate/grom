package users

import (
	"reflect"
	"testing"
	"time"

	"github.com/solargate/grom/internal/workouts"
)

func TestWeeklyStatsUsesUTCWeeksAcrossYears(t *testing.T) {
	now := time.Date(2027, 1, 4, 21, 0, 0, 0, time.UTC)
	midnight := now.Truncate(24 * time.Hour)
	profile := Profile{UsedSportTypes: []string{"Ride", "Run", "Swim"}}
	profile.RebuildWorkoutStats([]workouts.Workout{
		{StartDate: midnight.AddDate(0, 0, -78), SportType: "Ride", DurationSeconds: 10},
		{StartDate: midnight.AddDate(0, 0, -77), SportType: "Ride", DurationSeconds: 11},
		{StartDate: midnight.Add(-time.Second).In(time.FixedZone("UTC+02", 7200)), SportType: "Run", DurationSeconds: 12, Distance: 100},
		{StartDate: midnight, SportType: "Run", DurationSeconds: 30, Distance: 120.5},
		{StartDate: now, SportType: "Run", DurationSeconds: 40, Distance: 300},
		{StartDate: now, SportType: "Ride", DurationSeconds: 50},
		{StartDate: now.AddDate(0, 0, 1), SportType: "Swim", DurationSeconds: 300},
	})

	stats := profile.WeeklyStats(now)
	if err := stats.Validate(); err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(stats.UsedSportTypes, profile.UsedSportTypes) {
		t.Fatalf("used sports = %v", stats.UsedSportTypes)
	}
	if first := stats.Weeks[0]; first.StartDate != "2026-10-19" || first.DurationSeconds != 11 {
		t.Fatalf("first week = %+v", first)
	}
	if empty := stats.Weeks[1]; empty.DurationSeconds != 0 || len(empty.BySport) != 0 {
		t.Fatalf("empty week = %+v", empty)
	}
	if previous := stats.Weeks[10]; previous.StartDate != "2026-12-28" || previous.DurationSeconds != 12 {
		t.Fatalf("previous week = %+v", previous)
	}
	want := WorkoutWeekStats{
		StartDate:       "2027-01-04",
		DurationSeconds: 120,
		BySport: map[string]SportWeekStats{
			"Run":  {DurationSeconds: 70, DistanceM: 420.5},
			"Ride": {DurationSeconds: 50},
		},
	}
	if got := stats.Weeks[11]; !reflect.DeepEqual(got, want) {
		t.Fatalf("current week = %+v, want %+v", got, want)
	}
}
