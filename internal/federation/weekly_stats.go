package federation

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/solargate/grom/internal/social"
	"github.com/solargate/grom/internal/storage/blob"
	"github.com/solargate/grom/internal/users"
)

const WeeklyStatsActorField = "gromWeeklyStats"

// FetchWeeklyStats returns nil when the actor does not advertise weekly statistics.
func FetchWeeklyStats(ctx context.Context, client *http.Client, blobs blob.Store, parsed social.ParsedHandle) (*users.WeeklyWorkoutStats, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	actor, source, err := fetchActorDocument(ctx, client, blobs, parsed)
	if err != nil {
		return nil, err
	}
	link, exists := actor[WeeklyStatsActorField]
	if !exists {
		return nil, nil
	}
	endpoint, _ := link.(string)
	if !sameHTTPSOrigin(source, endpoint) {
		return nil, errors.New("weekly statistics URL differs from actor origin")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Accept", "application/activity+json")
	if err := signOutboundGET(blobs, req); err != nil {
		return nil, err
	}
	// A signature is bound to the request URL. Use the advertised URL directly.
	statsClient := *client
	statsClient.CheckRedirect = func(*http.Request, []*http.Request) error {
		return http.ErrUseLastResponse
	}
	resp, err := statsClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("remote weekly statistics: status %d", resp.StatusCode)
	}
	const maxBody = 1 << 20
	body, err := io.ReadAll(io.LimitReader(resp.Body, maxBody+1))
	if err != nil {
		return nil, err
	}
	if len(body) > maxBody {
		return nil, errors.New("remote weekly statistics response is too large")
	}
	var stats users.WeeklyWorkoutStats
	if err := json.Unmarshal(body, &stats); err != nil {
		return nil, err
	}
	if err := stats.Validate(); err != nil {
		return nil, err
	}
	return &stats, nil
}

func sameHTTPSOrigin(source, target string) bool {
	a, err := url.Parse(source)
	if err != nil || a.Scheme != "https" || a.Hostname() == "" {
		return false
	}
	b, err := url.Parse(target)
	if err != nil || b.Scheme != "https" || b.User != nil || b.Fragment != "" {
		return false
	}
	port := func(u *url.URL) string {
		if value := u.Port(); value != "" {
			return value
		}
		return "443"
	}
	return strings.EqualFold(a.Hostname(), b.Hostname()) && port(a) == port(b)
}
