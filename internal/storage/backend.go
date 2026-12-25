package storage

import (
	"context"

	"github.com/solargate/grom/internal/auth/pat"
	"github.com/solargate/grom/internal/auth/reset"
	"github.com/solargate/grom/internal/equipment"
	"github.com/solargate/grom/internal/federation"
	"github.com/solargate/grom/internal/notifications"
	"github.com/solargate/grom/internal/social"
	"github.com/solargate/grom/internal/storage/blob"
	"github.com/solargate/grom/internal/users"
	"github.com/solargate/grom/internal/workouts"
)

type Backend interface {
	Users() users.Repository
	// GetProfileWithWorkoutTotal fills missing workout statistics and reconciles used sports.
	GetProfileWithWorkoutTotal(userID string) (*users.Profile, error)
	Workouts() *workouts.Service
	Likes() workouts.LikesRepository
	Comments() workouts.CommentsRepository
	Equipment() equipment.Repository
	Social() social.Repository
	Federation() federation.Storage
	Blobs() blob.Store
	ResetTokens() reset.TokenStore
	PAT() pat.Repository
	PushSubscriptions() notifications.Repository

	// PurgeUser permanently removes the account and all related data for both
	// this user and cross-user references (follows, likes/comments, inbox caches).
	// localHandle is nickname@domain as used in social likes/comments.
	PurgeUser(userID, nickname, localHandle string) error

	Close() error
	Ping(ctx context.Context) error
}
