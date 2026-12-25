package users

import (
	"cmp"
	"slices"
)

// ReconcileUsedSports keeps the order of sports still present in the workout
// history and puts the sport of a newly saved workout first. For sports without
// a recorded position, the latest UTC start day provides a fallback order.
func (p *Profile) ReconcileUsedSports(savedSport string) bool {
	if !p.HasWorkoutStats() {
		return false
	}

	latestDay := make(map[string]string, len(p.UsedSportTypes))
	for day, rows := range *p.Workouts {
		for _, row := range rows {
			if sport := row.SportType; sport != "" && day > latestDay[sport] {
				latestDay[sport] = day
			}
		}
	}
	var ordered []string
	if _, ok := latestDay[savedSport]; ok {
		ordered = append(ordered, savedSport)
		delete(latestDay, savedSport)
	}
	for _, sport := range p.UsedSportTypes {
		if _, ok := latestDay[sport]; ok {
			ordered = append(ordered, sport)
			delete(latestDay, sport)
		}
	}
	if len(latestDay) > 0 {
		missing := make([]string, 0, len(latestDay))
		for sport := range latestDay {
			missing = append(missing, sport)
		}
		slices.SortFunc(missing, func(a, b string) int {
			return cmp.Or(cmp.Compare(latestDay[b], latestDay[a]), cmp.Compare(a, b))
		})
		ordered = append(ordered, missing...)
	}
	if slices.Equal(p.UsedSportTypes, ordered) {
		return false
	}
	p.UsedSportTypes = ordered
	return true
}
