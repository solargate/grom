package v1

import (
	"log/slog"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/solargate/grom/internal/users"
	"github.com/solargate/grom/internal/workouts"
)

type ProfileResponse struct {
	TotalWorkouts        int                 `json:"total_workouts"`
	LastSportType        string              `json:"last_sport_type,omitempty"`
	LastEquipmentBySport map[string][]string `json:"last_equipment_by_sport,omitempty"`
	UsedSportTypes       []string            `json:"used_sport_types,omitempty"`
}

func toProfileResponse(profile *users.Profile) ProfileResponse {
	if profile == nil {
		return ProfileResponse{}
	}
	response := ProfileResponse{
		LastSportType:        profile.LastSportType,
		LastEquipmentBySport: profile.LastEquipmentBySport,
		UsedSportTypes:       profile.UsedSportTypes,
	}
	if profile.TotalWorkouts != nil {
		response.TotalWorkouts = *profile.TotalWorkouts
	}
	return response
}

// getProfile godoc
// @Summary      Get current user's workout total and profile preferences
// @Description  Returns the total number of saved local workouts, last sport type, last equipment by sport, and used sport types ordered by most recent create/update.
// @Tags         profile
// @Produce      json
// @Security     BearerAuth
// @Success      200  {object}  ProfileResponse
// @Failure      401  {object}  ErrorResponse  "Unauthorized"
// @Failure      500  {object}  ErrorResponse  "Internal server error"
// @Router       /profile [get]
func (a *App) getProfile(ctx *gin.Context) {
	userID, err := a.currentUserID(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, ErrorResponse{Error: "user not found"})
		return
	}

	ctx.Header("Cache-Control", "no-store")
	profile, err := a.Backend.GetProfileWithWorkoutTotal(userID)
	if err != nil {
		respondInternal(ctx, "failed to load profile", err)
		return
	}
	ctx.JSON(http.StatusOK, toProfileResponse(profile))
}

func (a *App) saveLastEquipmentForSport(userID, sportType string, equipmentIDs []string) {
	if err := a.Users.SetLastEquipmentForSport(userID, sportType, equipmentIDs); err != nil {
		slog.Warn("failed to save last equipment for sport",
			"user_id", userID,
			"sport_type", sportType,
			"err", err,
		)
	}
}

func (a *App) touchLastEquipmentFromWorkout(userID string, workout *workouts.Workout) {
	if workout == nil {
		return
	}
	a.saveLastEquipmentForSport(userID, workout.SportType, workoutEquipmentIDs(workout.Equipment))
}

// RefreshLastSportType rescans the user's workouts and stores the sport of the newest one.
func (a *App) RefreshLastSportType(nickname, userID string) error {
	a.lastSportMu.Lock()
	defer a.lastSportMu.Unlock()

	items, err := a.Workouts.List(nickname)
	if err != nil {
		return err
	}
	return a.Users.SetLastSportType(userID, workouts.NewestSportType(items))
}

func (a *App) scheduleRefreshLastSportType(nickname, userID string) {
	a.profileRefreshWG.Add(1)
	go func() {
		defer a.profileRefreshWG.Done()
		if err := a.RefreshLastSportType(nickname, userID); err != nil {
			slog.Warn("failed to refresh last sport type",
				"user", nickname,
				"user_id", userID,
				"err", err,
			)
		}
	}()
}
