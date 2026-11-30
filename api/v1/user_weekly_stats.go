package v1

import (
	"log/slog"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/solargate/grom/internal/config"
	fed "github.com/solargate/grom/internal/federation"
	"github.com/solargate/grom/internal/social"
)

// getUserWeeklyStats godoc
// @Summary      Get weekly workout statistics
// @Description  Returns 12 UTC weeks, oldest first, with duration and sport breakdowns for a local or federated user.
// @Tags         users
// @Produce      json
// @Security     BearerAuth
// @Param        handle  path  string  true  "Nickname or handle (URL-encoded)"
// @Success      200  {object}  users.WeeklyWorkoutStats
// @Success      204  "Remote actor does not advertise weekly statistics"
// @Failure      400  {object}  ErrorResponse  "Invalid handle or federation disabled"
// @Failure      401  {object}  ErrorResponse  "Unauthorized"
// @Failure      404  {object}  ErrorResponse  "Local user not found"
// @Failure      500  {object}  ErrorResponse  "Internal server error"
// @Failure      502  {object}  ErrorResponse  "Failed to load remote weekly statistics"
// @Router       /users/{handle}/weekly-stats [get]
func (a *App) getUserWeeklyStats(ctx *gin.Context) {
	if _, err := a.currentUserID(ctx); err != nil {
		ctx.JSON(http.StatusUnauthorized, ErrorResponse{Error: "user not found"})
		return
	}
	ctx.Header("Cache-Control", "no-store")
	parsed, err := a.Social.ParseHandle(ctx.Param("handle"))
	if err != nil {
		handleSocialError(ctx, err)
		return
	}
	if parsed.IsLocal {
		user, err := a.Users.FindByNickname(parsed.Nickname)
		if err != nil {
			handleSocialError(ctx, social.ErrUserNotFound)
			return
		}
		profile, err := a.Backend.GetProfileWithWorkoutTotal(user.ID)
		if err != nil {
			respondInternal(ctx, "failed to load weekly statistics", err)
			return
		}
		ctx.JSON(http.StatusOK, profile.WeeklyStats(time.Now()))
		return
	}
	if !config.Cfg.Federation.Enabled {
		handleSocialError(ctx, social.ErrRemoteNotReady)
		return
	}
	stats, err := fed.FetchWeeklyStats(ctx.Request.Context(), a.federationHTTPClient(), a.Blobs, parsed)
	if err != nil {
		slog.Warn("failed to load remote weekly statistics", "handle", parsed.Handle, "err", err)
		ctx.JSON(http.StatusBadGateway, ErrorResponse{Error: "failed to load remote weekly statistics"})
		return
	}
	if stats == nil {
		ctx.Status(http.StatusNoContent)
		return
	}
	ctx.JSON(http.StatusOK, stats)
}

func (a *App) federatedWeeklyStats(ctx *gin.Context) {
	ctx.Header("Vary", "Signature, Accept")
	ctx.Header("Cache-Control", "no-store")
	if !wantsActivityJSON(ctx) {
		ctx.Status(http.StatusNotFound)
		return
	}
	if err := a.requireAuthorizedFetch(ctx); err != nil {
		ctx.Status(http.StatusUnauthorized)
		return
	}
	user, err := a.Users.FindByNickname(ctx.Param("nickname"))
	if err != nil {
		ctx.Status(http.StatusNotFound)
		return
	}
	profile, err := a.Backend.GetProfileWithWorkoutTotal(user.ID)
	if err != nil {
		respondInternal(ctx, "failed to load weekly statistics", err)
		return
	}
	ctx.Header("Content-Type", "application/activity+json")
	ctx.JSON(http.StatusOK, profile.WeeklyStats(time.Now()))
}
