package users

import (
	"errors"
	"math"
	"slices"
	"time"
)

const weeklyStatsCount = 12

type SportWeekStats struct {
	DurationSeconds int64   `json:"duration_seconds"`
	DistanceM       float64 `json:"distance_m"`
}

type WorkoutWeekStats struct {
	StartDate       string                    `json:"start_date"`
	DurationSeconds int64                     `json:"duration_seconds"`
	BySport         map[string]SportWeekStats `json:"by_sport"`
}

type WeeklyWorkoutStats struct {
	UsedSportTypes []string           `json:"used_sport_types"`
	Weeks          []WorkoutWeekStats `json:"weeks"`
}

// WeeklyStats summarizes the profile's UTC start days through today.
func (p *Profile) WeeklyStats(now time.Time) WeeklyWorkoutStats {
	now = now.UTC()
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	daysSinceMonday := (int(today.Weekday()) + 6) % 7
	oldest := today.AddDate(0, 0, -daysSinceMonday-7*(weeklyStatsCount-1))
	stats := WeeklyWorkoutStats{
		UsedSportTypes: slices.Clone(p.UsedSportTypes),
		Weeks:          make([]WorkoutWeekStats, weeklyStatsCount),
	}
	if stats.UsedSportTypes == nil {
		stats.UsedSportTypes = []string{}
	}
	for i := range stats.Weeks {
		start := oldest.AddDate(0, 0, i*7)
		week := WorkoutWeekStats{StartDate: start.Format(time.DateOnly), BySport: make(map[string]SportWeekStats)}
		if p.Workouts != nil {
			for day := start; day.Before(start.AddDate(0, 0, 7)) && !day.After(today); day = day.AddDate(0, 0, 1) {
				for _, row := range (*p.Workouts)[day.Format(time.DateOnly)] {
					duration := int64(max(0, row.DurationSeconds))
					sport := week.BySport[row.SportType]
					sport.DurationSeconds += duration
					if row.DistanceM > 0 && !math.IsInf(row.DistanceM, 1) {
						sport.DistanceM += row.DistanceM
					}
					week.BySport[row.SportType] = sport
					week.DurationSeconds += duration
				}
			}
		}
		stats.Weeks[i] = week
	}
	return stats
}

// Validate checks the shape and totals of a remote aggregate.
func (s WeeklyWorkoutStats) Validate() error {
	if s.UsedSportTypes == nil || len(s.Weeks) != weeklyStatsCount {
		return errors.New("invalid weekly workout statistics")
	}
	var previous time.Time
	for i, week := range s.Weeks {
		start, err := time.Parse(time.DateOnly, week.StartDate)
		if err != nil || start.Weekday() != time.Monday ||
			(i > 0 && !start.Equal(previous.AddDate(0, 0, 7))) || week.DurationSeconds < 0 || week.BySport == nil {
			return errors.New("invalid workout week")
		}
		total := week.DurationSeconds
		for _, sport := range week.BySport {
			if sport.DurationSeconds < 0 || sport.DurationSeconds > total ||
				sport.DistanceM < 0 || math.IsInf(sport.DistanceM, 0) || math.IsNaN(sport.DistanceM) {
				return errors.New("invalid weekly sport totals")
			}
			total -= sport.DurationSeconds
		}
		if total != 0 {
			return errors.New("inconsistent weekly duration")
		}
		previous = start
	}
	return nil
}
