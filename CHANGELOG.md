# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

`[Unreleased]` bullets use a component prefix: **UI:** (Flutter, all clients), **Android:** (Android-only), **Server:**, **Docs:**, **CI:**. Optional `### Google Play` is the English Play Store "What's new" (≤500 characters); release CI omits that block from the GitHub release body.

## [Unreleased]

### Google Play

- Recently saved sports appear first in My workouts and the weekly chart. Sports disappear when their last workout is removed.

### Fixed

- **Server:** Update the used sports list when a workout is saved or deleted so the workout filter and weekly chart show the current sports in save order.
- **UI:** Keep the latest sport filter options when profile refreshes overlap.

## [0.20.3] - 2027-01-03

### Google Play

- Enter workout durations without clearing prefilled zeros.

### Added

- **Server:** Include a systemd service in the Linux release archive for automatic startup, restart on failure, and logging to the journal.
- **Server:** Publish Linux amd64 and arm64 Docker images under one version tag in GHCR, and provide a standalone Linux arm64 release archive.

### Fixed

- **UI:** Open workout duration fields blank for zero values and focus Minutes when no duration is set.

## [0.20.2] - 2026-12-22

### Google Play

- Pace charts stay continuous and readable through brief stops.

### Fixed

- **UI:** Use a distance-weighted pace scale and connect readings across near-stops to keep the pace chart continuous and readable.

## [0.20.1] - 2026-12-21

### Google Play

- Pace charts stay readable when a brief slowdown produces an extreme pace.

### Fixed

- **UI:** Keep the pace chart readable by showing unusually slow outliers as gaps in the line.

## [0.20.0] - 2026-12-01

### Google Play

- The weekly workout chart now shows the selected week's date range above the totals.
- Import recent public Garmin Connect workouts with your own Personal API key.
- Sync Strava and Garmin from one button and see the result for each service.
- Garmin and Strava now use matching settings fields and concise sync results.

### Added

- **Android:** Connect Garmin on the External services tab and sync recent public workouts from Home. Grom preserves original FIT files when available.

### Changed

- **Android:** Use one Home sync button for all enabled workout sources and show progress and results by service.
- **Android:** Match Garmin settings fields and sync notices to Strava, and keep the saved Garmin key visible as dots.
- **Android:** Simplify Garmin settings and save the sync limit when leaving the field.
- **UI:** Show the selected week's date range above the workout totals in profiles and remove the redundant **This week** heading.

## [0.19.0] - 2026-11-30

### Google Play

- Your profile now shows your total number of workouts.
- Explore the last 12 weeks of workouts by sport in your profile and other athletes' profiles.
- You can delete all your workout data from your profile and keep your account.

### Added

- **UI:** Show the total number of saved workouts in your profile on web and Android.
- **UI:** Show an interactive chart of weekly workout distance or time by sport in your profile and other athletes' profiles.
- **UI:** Use **Delete workouts** in your profile to clear your saved workouts after confirming your password. Your account and equipment stay available.
- **Server:** Store private daily workout history with sport, duration, and distance in both storage drivers.

### Changed

- **Docs:** Lead with ready-to-run server releases, document backup and restore, and update migration, import, and workout deletion guides.
- **Docs:** Describe Grom’s principles in clearer language across the English, Russian, and German documentation.

## [0.18.2] - 2026-11-27

### Google Play

- Finished GPS tracks can be recovered after a restart or a failed save.
- Opening a GPX or FIT file from another app keeps Grom responsive.

### Fixed

- **Server:** Preserve concurrent likes and comments and prevent duplicate or partial workouts during import.
- **Server:** Recover interrupted Strava import jobs and isolate cleanup between consecutive uploads.
- **Server:** Show all workouts in paginated feeds when timestamps or federated workout IDs overlap.
- **Server:** Verify migrated record contents and keep the previous bbolt database in place until migration succeeds.
- **UI:** Time out stalled server requests and file uploads.
- **Android:** Keep finished GPS tracks on the device until the workout is saved or the track is removed.
- **Android:** Read shared Open with tracks in the background and enforce the workout track size limit.
- **Docs:** Fix missing screenshots on the Russian and German documentation homepages.

## [0.18.1] - 2026-10-28

### Google Play

- Tighter spacing around profile info and follow/follower cards on Android
- Tap your own name or avatar to open your Profile; Back returns where you were

### Added

- **UI:** Tapping yourself (feed, search, likes, comments, follow lists) opens your Profile with the usual Back stack (no-op only when already on side-menu Profile)

### Changed

- **Android:** Smaller gap between profile identity and follow-count cards (and between the two count cards); tighter left/top/right page inset; web unchanged

## [0.18.0] - 2026-10-04

### Google Play

- Android system notifications when someone likes or comments on your workout, or follows you
- Like and comment alerts collapse into a count when several arrive for the same workout

### Added

- **Server:** Web Push notifications for likes and comments on owned local workouts (including federated remotes); VAPID keys auto-created under `storage.location/notifications/`; `POST/DELETE /api/v1/notifications/push`; `vapid_public_key` on `/server-info`
- **Server:** Web Push when a local or federated user follows you (`user.followed`)
- **Android:** UnifiedPush + system notifications for likes/comments with per-workout collapse, localized copy, and deep link to the workout
- **Android:** System notification for new followers (title only, no collapse); tap opens the follower’s profile
- **Docs:** Admin and user notes for push notifications; privacy policy covers device push subscriptions

### Fixed

- **Android:** Social notifications (likes, comments, followers) use a monochrome Grom bolt small icon instead of the opaque launcher (empty circle next to the app name)

## [0.17.1] - 2026-10-02

### Google Play

- When your session expires, the app opens Sign in and remembers your email
- Fix: strength and indoor workouts from a Strava ZIP no longer show an empty speed chart

### Fixed

- **UI:** Expired session JWT signs you out and opens Sign in with a clear message (and remembers the last email); cold start with an expired token stays a quiet guest screen
- **Server:** All-zero speed chart series (common on Strava ZIP strength/indoor FIT tracks) are treated as empty on build and read, so blank speed charts are not shown
- **UI:** Speed chart is hidden when every sample is 0 km/h

## [0.17.0] - 2026-09-30

### Google Play

- Cadence chart on cycling and running workouts, with average cadence in stats
- Running and walking workouts show a pace chart instead of speed (average and best pace)

### Added

- **UI:** Cadence chart on workout detail for cycling and foot sports (except wheelchair) when track cadence exists — rpm for cycling, steps/min for foot (Strava-style ×2 display); average and max under the chart; average cadence in the stats grid
- **Server:** Precomputed cadence chart sidecar and `GET /workouts/{id}/cadence`; workout list/detail responses include `cadence_avg` / `cadence_max`
- **Docs:** User overview notes cadence charts and units by sport category
- **UI:** Foot-category workouts (run, walk, hike, etc.) show a pace chart on the detail screen instead of speed, with average and best pace; other sports keep the speed chart
- **Docs:** User overview notes pace vs speed charts by sport category

### Changed

- **UI:** Pace values show a localized `/km` unit in stats and on the pace chart (tooltip, average, best)

## [0.16.0] - 2026-09-29

### Google Play

- Strava API sync attaches FIT tracks with heart rate even for indoor and strength workouts
- Strava imports keep cadence, power, and calories from the activity when available
- Strength and indoor Strava imports no longer show an empty speed chart
- Strava API imports keep the original recording device name on FIT tracks

### Added

- **Server:** `POST /workouts` accepts optional `heart_rate_avg` / `heart_rate_max`, `cadence_avg` / `cadence_max`, `watts_avg` / `watts_max`, and `calories` (JSON and multipart); preserved when a track is attached
- **Android:** Strava API sync builds a FIT from all available Strava streams (not GPX), including HR/speed without GPS for indoor and strength activities
- **Docs:** Strava API import docs describe FIT tracks, full stream keys, and summary sensor metrics

### Changed

- **Android:** Strava API sync sends heart rate, cadence, power, and calories from the Strava activity summary even when streams are unavailable
- **Android:** Strava FIT export omits empty or all-zero sensor channels (e.g. speed) so unused charts are not created
- **Android:** Strava API FIT embeds Strava `device_name` as FileId `product_name` (no manufacturer=development), so workouts keep the recording device instead of "Development"
- **Server:** Speed chart series is not derived from timed samples without GPS, device distance, or explicit speed (avoids empty speed charts on HR-only tracks)
- **Docs:** Strava API import notes that empty streams are omitted from the generated FIT and that FIT carries Strava `device_name`

### Fixed

- **UI:** Tab / Shift+Tab no longer moves focus into the left side navigation (permanent wide menu and narrow drawer); header and FAB stay in tab order

## [0.15.0] - 2026-09-26

### Google Play

- Open another athlete’s profile from the feed, search, likes, comments, and follow lists
- Other profiles stay in the main app navigation with the side menu
- Other profiles show Follow/Unfollow, follow counts, and their workout cards
- Local workouts are visible to signed-in users without following first
- Fix: searching a remote user with an avatar no longer blanks the web UI
- Fix: remote Grom profiles show workout map previews and author avatars

### Added

- **UI:** Tap another user (feed author, search, follow lists, likes, comments) to open their profile inside the main shell (side menu stays; Profile selected); Back returns through nested profiles then to the previous section; workouts from other profiles open in-shell too
- **UI:** Other-user profile shows Follow/Unfollow on the identity card, Following/Followers counts, and a paginated workout list (own Profile tab unchanged — no workout list)
- **Server:** `GET /api/v1/users/{handle}` public profile (with `viewer_follow`); `…/following`, `…/followers`, `…/workouts` for local and remote (Grom) users
- **Server:** Local users’ workouts readable by any JWT without a follow (PAT still own-only)
- **Server:** ActivityPub outbox lists public Create workout activities; GET followers/following collections; GET `/users/{nick}/workouts/{id}` workout objects for live remote fetch
- **Server:** Remote Grom profile workouts from outbox (`object_id`); map/track/charts via live object fetch without inbox write; likes/comments on remote still require Follow
- **Docs:** User overview covers viewing other profiles inside the shell (side menu, Back stack) and public local workouts

### Changed

- **UI:** Empty states for following/followers lists are short in all locales (EN/RU/DE)
- **UI:** Profile replaces inline follower/following lists with compact count cards (Following left, Followers right); tap opens a dialog or sheet with the list (following count is active only; pending still appear in the list)
- **UI:** User search list rows align avatar and Follow with the search field edges for more nickname/handle space
- **UI:** Other-user profiles and their workouts no longer open as a full-screen route over the shell

### Fixed

- **Server:** Remote Grom profile workout cards show map previews and author avatars (honor lightweight outbox `hasMapPreview`; cache same-origin author avatar on workout list)
- **UI/Server:** Federated user search no longer blanks the Flutter web UI when the remote user has an avatar (same-origin cached avatar URL; skip unsafe cross-origin NetworkImage on web)

## [0.14.0] - 2026-09-22

### Google Play

- User search shows local users with avatars and Follow/Unfollow icons

### Added

- **Server:** `GET /api/v1/users` lists all local users on the instance (excluding the current user)
- **UI:** User search opens with the full local user catalog; empty search restores the catalog; search by query unchanged
- **Docs:** User overview notes the local user list on User search

### Changed

- **UI:** User search Follow/Unfollow controls are icon-only (`person_add` / `person_remove`) to save space
- **UI:** User search list rows show user avatars (same as Profile following/followers)
- **Docs:** User overview notes icon Follow/Unfollow on User search

## [0.13.1] - 2026-09-11

### Google Play

- Strava API import keeps Strava distance, time, speed, and elevation even when the GPS track is incomplete

### Fixed

- **Server:** Creating a workout with a track no longer overwrites client-provided `start_date`, durations, `distance`, speeds, or elevation; the track fills only empty metrics (fixes Strava API import when GPS streams are incomplete)
- **Android:** Strava API sync sends `elevation_gain` / `elevation_low` / `elevation_high` from the Strava activity when present
- **Docs:** Strava API and bulk-import docs describe preserved activity metrics vs track attach

## [0.13.0] - 2026-09-05

### Google Play

- Open GPX/FIT tracks via "Open with"
- Android: import recent Strava workouts via your own Strava API app (Home sync)
- Strava API import keeps the original recording device name
- Strava API import includes heart-rate when Strava provides it

### Added

- **Android:** Strava API import (BYO Client ID/Secret on Integration, Connect with Strava OAuth, Home sync of recent activities with configurable count default 10, `external_id` dedup, GPX from streams, best-effort photos)
- **Docs:** Strava API import guide (EN/RU/DE)

### Changed

- **Android:** Strava API import embeds heart-rate from Strava streams into the synthetic GPX (`gpxtpx:hr`) so the server builds the HR chart and avg/max
- **CI:** Release CI uploads the Android AAB to Google Play open testing (`beta`) as a draft, instead of closed testing (`alpha`)
- **CI:** Verify runs Android JVM unit tests (`:app:testDebugUnitTest`); `make test-android-unit` / `make test` include them; commit the Android Gradle Wrapper for CI
- **CI:** Android unit job writes `local.properties` (`flutter.sdk` / `sdk.dir`) before Gradle; uses `gradle/actions/setup-gradle@v5` (Node 24)
- **CI:** Job summaries for Go / Flutter (test counts) and Swagger / Changelog / Catalog (sync status; diff details on failure)

### Fixed

- **Android:** Strava API import sets workout `device` from Strava `device_name` (server accepts optional `device` on create; FIT track device still wins when present)
- **Android:** Strava Connect OAuth uses a custom-scheme redirect and JSON token exchange without `redirect_uri`
- **Android:** “Open with” for `.gpx` / `.fit` from Google Drive and similar apps (VIEW/EDIT on MainActivity with broad MIME; copy Drive content URIs to cache; reject non-tracks after open)
- **Server:** Strava bulk import: gear from `shoes.csv` / `bikes.csv` is matched by brand, model and nickname (as `activities.csv` writes them), so shoes no longer land in the `other` category and gear without a nickname is recognized

## [0.12.0] - 2026-09-04

### Google Play

- Import GPX/FIT tracks via the system file picker (Integration); Health Sync + Google Drive removed
- My workouts list: rows sit flush with thin dividers instead of gaps between items

### Added

- **UI:** Integration → **Import tracks**: multi-select `.gpx` / `.fit` via the system file picker (web and Android), progress bar, snackbar summary, and `external_id` dedup (`device-import` + file fingerprint)
- **Server:** `POST /workouts/parse-track` returns optional `sport_type` parsed from FIT/GPX; add-workout and batch import apply it when present
- **Server:** ActivityPub HTTP Signatures (cavage-12): signed outbound delivery and GETs (instance actor at `/actor`), required signatures on inbound inboxes, optional `federation.authorized_fetch` (default on), shared-inbox routing, and sharedInbox fan-out dedupe

### Changed

- **Android:** Removed Health Sync + Google Drive OAuth import (`drive.readonly`); use system file picker instead (Drive may still appear in the OS picker sidebar without app OAuth)
- **Docs:** Replaced Health Sync + Google Drive guide with [Import tracks](docs/integrations/import-tracks.md); privacy policy no longer describes Google Sign-In / Drive scopes
- **UI:** My workouts list layout on mobile: rows are flush with full-width thin dividers instead of 8 px gaps; card layout and web unchanged
- **Docs:** Federation configuration documents HTTP Signatures, authorized fetch, and the instance actor
- **Docs:** documentation site custom domain [https://grom.solargate.team/](https://grom.solargate.team/) (was `https://solargate.github.io/grom/`)
- **UI:** About screen privacy policy link points to `https://grom.solargate.team/privacy/`

### Fixed

- **Server:** Federated workout `Like` / `Undo` (and comment Note Create/Delete) delivered to the shared inbox are routed to the workout owner; outbound likes address the owner in `to`
- **Server:** Race between async profile sport refresh and remembering a newly used sport type could drop entries from `used_sport_types`
- **Server:** Federated `Accept` delivered to the shared inbox no longer leaves the follow stuck in `pending` (route by follower / follow activity id)

## [0.11.0] - 2026-08-23

### Google Play

- Home → My workouts: filter by sport type; toggle compact list vs cards
- Workout detail: equipment icon wraps with its name

### Added

- **UI:** Home → **My workouts**: filter button opens sport-type toggles from the profile `used_sport_types` list; filters `GET /workouts?scope=own` via optional `sport_types`
- **UI:** Home → **My workouts**: list/cards toggle in the app bar (between filter and Health Sync); compact rows show sport icon, date, name, and distance or duration by sport category; preference is saved locally
- **Docs:** Project mission and tagline on the docs homepage and repository README; expanded [About the project](docs/about.md) page (EN / RU / DE)
- **Server:** `server.registration` config option to control user registration (`open`, `closed`, `invite`); exposed via `/api/v1/server-info`
- **Server:** Profile `used_sport_types` (most recently created/updated sport first); exposed on `GET /api/v1/profile` and parsed by the Flutter client
- **Server:** Optional `sport_types` query on `GET /workouts` with `scope=own` (comma-separated; omit for all types; empty value returns an empty page)

### Changed

- **UI:** Home → **My workouts** compact list on mobile: shorter numeric date without time (year only when not the current year); web keeps the full date+time

### Fixed

- **UI:** Workout detail equipment line keeps each item’s icon with its name when wrapping
- **Server:** Web client loads CanvasKit from the Grom instance instead of `www.gstatic.com`, so the UI can open when Google's CDN is slow or blocked

## [0.10.0] - 2026-08-18

### Google Play

- Sign in: pick an approved or previously used server next to the server URL
- Side menu: Settings, then About, then Sign out

### Added

- **Android:** Login, register, and forgot-password: dropdown next to the server URL lists approved public instances and servers you have successfully signed in to (manual URL entry remains)
- **Docs:** How to pick an approved server in Android and how to list a public instance via pull request

### Changed

- **UI:** Side menu: Settings, then About, then Sign out (logged in); Settings then About when logged out
- **CI:** Release CI uploads the Android AAB to Google Play closed testing (`alpha`) as a draft, instead of internal testing
- **CI:** Release CI attaches English Play Store "What's new" from `### Google Play` (or a maintenance stub when the release has no UI/Android changes)
- **CI:** Validate `server-catalog.yaml` and keep the generated Flutter catalog in sync; Python tooling lives in `requirements.txt` (MkDocs + catalog)

### Fixed

- **Server:** bbolt: the newest workout is no longer listed twice on the first feed / own-workouts page when another local user also has workouts
- **Docs:** Install docs: OpenAPI regen target is `make apidoc` (there is no `make doc`)

## [0.9.1] - 2026-08-17

### Fixed

- Android: Health Sync + Google Drive no longer stays enabled after sign-out or a server URL change, so a later Grom account on the same device does not inherit Drive import

## [0.9.0] - 2026-08-16

### Added

- Logged-out Home screen: Grom logo and name, short product blurb, sign-in/register actions, and a mobile-only hint to enter the server address
- Account deletion from the profile menu: password confirmation, permanent wipe of user data (file and bbolt), ActivityPub `Delete` of the actor (best-effort), and incoming `Delete` Person handling in the federation inbox
- Profile screen: overflow menu (edit profile, delete account)
- Documentation site on GitHub Pages (MkDocs Material): full `docs/` published at `https://grom.solargate.team/`, including Privacy Policy at `/privacy/`
- Docs site locales: full Russian (`/ru/`) and German (`/de/`) translations via `mkdocs-static-i18n` (English remains canonical; Privacy Policy stays English-only for all locales)
- User docs: [Delete your Grom account](docs/user/delete-account.md) (web and Android steps, what data is removed; published at `/user/delete-account/` on the docs site)
- Privacy Policy content for Google Play and self-hosted use (roles, location/fitness data, optional Google Drive, federation, account deletion, 13+); About screen link to the published policy

### Changed

- Docs homepage (MkDocs / GitHub Pages): feature list and screenshot teaser aligned with the repository README; “I want to…” index kept as the main navigation
- `grom migrate-storage` copies personal access tokens between `file` and `bbolt`; password-reset tokens remain excluded
- `grom migrate-storage --verify` also compares profiles, speed/heart-rate chart counts, and PAT counts; legacy plain-text Like activity ids for local workouts are reconstructed when `federation.domain` is set
- Privacy policy source moved to `docs/privacy.md`; root `PRIVACY.md` is a stub with links to the docs and Pages URL

## [0.8.0] - 2026-08-13

### Added

- Personal access tokens (PAT): scoped API access for workouts and equipment via `grom_pat_…` tokens; `GET/POST /api/v1/auth/pat`, `DELETE /api/v1/auth/pat/{id}`; storage in `personal_access_tokens.yaml` / bbolt `personal_access_tokens`; Integration screen tab **Grom** for token management (tab **External services** for Strava and Health Sync)
- Tests: chart Y-axis helper, login/forgot/reset password and create-workout defaults (Flutter); migrate reset-token exclusion, file profile store, mailer SMTP validation, federation delivery and social search edge cases (Go)

### Changed

- Heart rate and speed chart Y axes start at `max(0, series min − 5)` instead of 0, so the plotted range is easier to read
- Gin debug mode (`[GIN-debug]`) only when `logging.level` is `debug`; otherwise release mode

### Fixed

- Mobile add-workout form: stop clipping the floating “Workout name” label at the top of the Manual tab

## [0.7.3] - 2026-08-09

### Fixed

- Android Health Sync: stop calling web-only `canAccessScopes` after Google Sign-In (it threw `UnimplementedError` and showed a generic sign-in failure); surface technical error detail in the snackbar when present

## [0.7.2] - 2026-08-09

### Fixed

- Android Health Sync: request Google Drive readonly scope explicitly and reconnect once after `invalid_token`, so Play/debug builds do not sync with a bare sign-in token

## [0.7.1] - 2026-08-09

### Changed

- Swagger: shared `ErrorResponse` example is now a neutral `"bad request"`; `@Failure` responses include short per-endpoint descriptions
- Swagger UI Try it out uses the current page origin (no hardcoded `localhost:8080`), so docs work via IP and domain as well as localhost
- Changes in CI (publishing in Google Play)

## [0.7.0] - 2026-08-08

### Added

- Optional ALTCHA captcha (`auth.captcha`, default off): proof-of-work on register, login, and password forgot; `GET /api/v1/captcha/challenge`, `captcha_enabled` on `/server-info`, Flutter checkbox widget
- Password reset via email: `POST /api/v1/auth/password/forgot` and `/reset`, opaque tokens (`reset_tokens.yaml` / bbolt `reset_tokens`), `mailer` config (log/smtp via go-mail, no local MTA), `auth.reset.public_base_url`, in-memory rate limits, and `password_reset_enabled` on `/server-info`
- Web UI reset page (`/reset-password`) and Forgot password flow on the login screen (mobile opens the email link in a browser)
- Mobile login/register: when the server field has no scheme or port, probe `GET /api/v1/status` over HTTPS then HTTP, update the field with the resolved URL (TLS/certificate errors still select HTTPS; if both fail, default to HTTPS as before)
- Android release allows cleartext HTTP so the client can reach local/LAN instances without TLS; iOS `Info.plist` sets `NSAllowsLocalNetworking` for the same local-HTTP case

### Changed

- Server URL field hint and validation copy no longer require typing `https://`

### Fixed

- Comment/like lists no longer crash when showing users without an avatar (`UserAvatar` only sets `onBackgroundImageError` when a network image is present)

## [0.6.0] - 2026-08-06

### Added

- Per-user `profile` preferences (`last_sport_type`, `last_equipment_by_sport`): file driver `users/<nickname>/profile.yaml`, bbolt bucket `user_profiles`; `GET /api/v1/profile`
- Creating a workout without `equipment_ids` uses equipment from the user's profile for that `sport_type` (explicit `[]` still means none)
- Workout likes with counts and liker lists in the list/detail UI; local + federated `Like`/`Undo`, file `likes.yaml`, bbolt likes buckets, and `GET/POST/DELETE /api/v1/workouts/{id}/likes`
- Workout comments (add/list/delete) on own and others' workouts; file `comments.yaml`, bbolt comment buckets, `GET/POST/DELETE /api/v1/workouts/{id}/comments`, federated `Create`/`Delete` Note with `inReplyTo`, and comments snapshot on Workout Update; UI comment control next to likes

### Changed

- **Breaking:** `last_equipment_by_sport` removed from user identity responses (`/auth/me`, login, register); clients should use `GET /api/v1/profile`
- New workout form defaults sport and equipment from `GET /api/v1/profile` (no extra own-workouts list for last sport)
- `last_sport_type` is the sport of the chronologically newest workout (`start_date`, then id); refreshed asynchronously after create/update/delete, and once at the end of a Strava import job
- File-driver outbound Like activity ids are stored as YAML (`object_id` + `activity_id`); plain-text activity-id-only files are still read and migrate via inbox reconstruction

### Fixed

- Android/iOS: tighter workout like/comment bar spacing (no bottom pad; IconButton vertical pad 8 with shrinkWrap)
- Federated workout comment/like avatars: recompute `is_local` from handle domain (ignore origin flag), store/export public avatar URLs, lazy-cache remote author avatars when listing, and warm avatar cache from workout comment/like snapshots
- `grom migrate-storage` now copies workout likes (local, federated cache, and outbound Like activity ids) between `file` and `bbolt`
- `grom migrate-storage` copies workout comments (local, federated cache, and outbound Create Note activity ids) between `file` and `bbolt`

## [0.5.0] - 2026-08-04

### Added

- Edit workout: add and remove photos (original + preview); `POST/DELETE /api/v1/workouts/{id}/media` with federation Update delivery
- Creating a workout without `equipment_ids` (JSON omit or multipart field absent) copies equipment from the previous workout of the same `sport_type`; an explicit empty list keeps the workout without equipment. Strava ZIP import is unchanged
- Integration screen shows Strava export instructions with an inline link to the Strava download page before the import button
- Android: Health Sync + Google Drive workout import (Integration toggle, Home sync button, Drive folder picker); `POST /workouts` accepts `external_id`; `GET /workouts/external` checks duplicates

### Fixed

- Android workout list: add 4px gaps under the map preview and photo strip so media is not flush against the map or card edge

### Changed

- Workout photo picker is disabled once 20 photos are selected (create and edit)
- New workout form defaults the sport type to the user's most recent workout (falls back to Run when none exist)
- Create/update workout requests from the Flutter client always send `equipment_ids` (including `[]`) so clearing equipment is distinct from omitting the field
- Workout `device` from FIT tracks drops the word "Strava" (e.g. Strava-reexported "Strava Wahoo ELEMNT" → "Wahoo ELEMNT"); track files are left unchanged
- **Breaking:** workout metadata field `strava_activity_id` replaced by `external_id` (`name` + `id`); Strava bulk import sets `name` to `strava`. Recreate storage or re-import after upgrade (no migration).

## [0.4.1] - 2026-07-30

### Added

- Create-workout form auto-fills the name from the localized sport type and updates it when the sport changes until the user edits the name
- `POST /api/v1/workouts/parse-track` returns optional `name` extracted from GPX metadata/track name or FIT workout / sport profile name

## [0.4.0] - 2026-07-29

### Added

- About screen shows the author name, source code repository, and app license
- Workout detail speed chart (distance km × speed km/h) with tap tooltip, avg/max rows; `GET /api/v1/workouts/{id}/speed` (precomputed chart, up to 500 points) and `speed_max_kmh` on workout responses
- Workout detail heart-rate chart (distance km or elapsed minutes × bpm, red fill) with tap tooltip, avg/max rows; `GET /api/v1/workouts/{id}/heartrate` (precomputed chart, up to 500 points); `heart_rate_max` on workout list/detail responses; `heartrate-chart.json` / bbolt `heart_rate_charts` (+ federated buckets)
- Sport types Nordic Walk (`NordicWalk`) and Ice Hockey (`IceHockey`); sport categories Strength, Team, and Racket

### Changed

- Equipment type "Shoes" uses the Material Symbols `steps` icon instead of the walking-person glyph
- Sport type picker regrouped (strength / team / racket categories) with updated labels, order, colors, and icons; Strava import IDs unchanged for existing sports
- **Breaking:** bbolt speed/heart-rate chart bucket values use packed binary instead of JSON (file driver still stores `speed-chart.json` / `heartrate-chart.json`). Recreate the bbolt database or re-attach tracks after upgrade.
- **Breaking:** speed chart storage replaces full speed sidecars (`speed.yaml` / `speed.json`): pre-downsampled chart only (`speed-chart.json` blob on file driver; `speed_charts` / `fed_speed_charts` bbolt buckets on bbolt driver). Re-upload workouts with tracks after upgrade.
- Heart-rate chart without GPS omits `distance_m`; the UI uses minutes from the first HR sample
- Speed and heart-rate charts keep finite zero samples (`speed_kmh` / `heart_rate_bpm` >= 0); NaN/Inf are still dropped. Toggle via `tracks.SpeedChartZeroPolicy` / `tracks.HeartRateChartZeroPolicy` (`ChartZeroKeep` or `ChartZeroOmit`). Re-attach tracks to refresh stored charts.

### Fixed

- `grom migrate-storage` copies speed/heart-rate charts between file JSON blobs and bbolt binary buckets (alongside other metadata)
- `/api/docs` (no trailing slash) redirects to `/api/docs/` so Swagger UI assets load instead of a blank page
- bbolt: renaming a workout (e.g. edit that changes `start_date`) migrates speed/heart-rate chart buckets instead of deleting them; edit form preserves start-time seconds so silent truncations no longer trigger a rename

## [0.3.0] - 2026-07-27

### Added

- User and admin documentation under `docs/` (overview with Android screenshots, install, configuration); root README shortened as the entry point
- Structured server logging via `log/slog` with configurable `logging.level` (`debug`/`info`/`warn`/`error`) and `logging.format` (`text`/`json`); HTTP access logs through Gin middleware
- Unexpected API 500s log the underlying error (with request id when available); panic recovery goes through slog
- Auth signals: `login_failed` / `user_registered` / `register_conflict` (passwords never logged)
- Federation publish logs inbox-list failures and track/media read warnings instead of failing silently
- Strava import result reports `media_missing`: photo files referenced in `activities.csv` but absent from the ZIP archive
- Branded app icons and web favicon from the Grom logo (Android, iOS, web)
- Equipment list shows accumulated distance (km) per item; updated automatically when workouts change or after Strava bulk import

### Changed

- **Breaking:** Default autocert ACME cache is `acme-cache` next to the grom binary (no longer `{storage.location}/acme-cache`). Move an existing cache or set `server.tls.autocert.cache_dir` to the old path before upgrading
- Equipment navigation menu icon: inventory (`inventory_2`) instead of sports whistle
- Workout list cards no longer show equipment; detail view shows it below the stats table
- Workout track overlay on interactive maps and static map previews uses orange (`#F45E1E`) instead of blue

### Fixed

- Returning from workout detail keeps the home feed/list scroll position and loaded pages

## [0.2.0] - 2026-07-26

### Added

- `GET /api/v1/workouts/{id}` to fetch a single workout (`?owner=` same as track/media)
- Edit own workouts from the detail menu (metadata and equipment), with ActivityPub `Update` delivery to followers
- Water sport type Packraft
- CI workflow on `master` and pull requests: Go vet/test/build, Flutter analyze/test, and swagger doc drift check
- `storage.driver: bbolt` — metadata in a Bolt DB (JSON), tracks/photos/avatars remain on the filesystem under `storage.location`
- `grom migrate-storage` to copy metadata between `file` and `bbolt` (`--from` / `--to`, optional `--dry-run` / `--verify` / `--force`)

### Changed

- **Breaking:** `GET /api/v1/workouts` returns a cursor page `{items, next_cursor, has_more}` instead of a bare array; query params `limit` (default 20, max 100) and `cursor`
- **Breaking:** `GET /api/v1/server_info` renamed to `GET /api/v1/server-info`
- Server CLI moved to Cobra: root starts the server (`--config` / `-c`), `gencerts` is a subcommand; `--help` and `--version` are available
- Relative TLS cert/key, federation CA, and autocert `cache_dir` paths resolve against the grom binary directory (same as `storage.location` / `temp_dir`)
- Newly allocated workout IDs are unique across all local users on the instance (existing data is left unchanged)

### Fixed

- Workout list enrichment no longer re-scans the workouts directory per item (O(N²) on large libraries)
- Workout create responses now report `has_map_preview` correctly after track attach and after adding photos

## [0.1.0] - 2026-07-18

First public release.

### Added

- Workout tracking with stats, notes, media, and map previews
- GPS track import (GPX, FIT) and live recording on Android
- Equipment management linked to workouts
- Social feed with local and federated follows (optional ActivityPub)
- Strava bulk import from a data export ZIP
- Embedded web UI served by the Go server and Android APK builds
- Locales: English, Russian, and German
- Unified versioning via `VERSION` (server binary and Flutter `--build-name`)
- Release CI: cross-platform server packages and APK on semver tags

### Changed

- Storage layout refactored behind a `storage.Backend` interface (filesystem driver)
- Workout card UI redesign

### Fixed

- Strava import: convert speed from mph to km/h where applicable

[Unreleased]: https://github.com/solargate/grom/compare/0.20.3...HEAD
[0.20.3]: https://github.com/solargate/grom/releases/tag/0.20.3
[0.20.2]: https://github.com/solargate/grom/releases/tag/0.20.2
[0.20.1]: https://github.com/solargate/grom/releases/tag/0.20.1
[0.20.0]: https://github.com/solargate/grom/releases/tag/0.20.0
[0.19.0]: https://github.com/solargate/grom/releases/tag/0.19.0
[0.18.2]: https://github.com/solargate/grom/releases/tag/0.18.2
[0.18.1]: https://github.com/solargate/grom/releases/tag/0.18.1
[0.18.0]: https://github.com/solargate/grom/releases/tag/0.18.0
[0.17.1]: https://github.com/solargate/grom/releases/tag/0.17.1
[0.17.0]: https://github.com/solargate/grom/releases/tag/0.17.0
[0.16.0]: https://github.com/solargate/grom/releases/tag/0.16.0
[0.15.0]: https://github.com/solargate/grom/releases/tag/0.15.0
[0.14.0]: https://github.com/solargate/grom/releases/tag/0.14.0
[0.13.1]: https://github.com/solargate/grom/releases/tag/0.13.1
[0.13.0]: https://github.com/solargate/grom/releases/tag/0.13.0
[0.12.0]: https://github.com/solargate/grom/releases/tag/0.12.0
[0.11.0]: https://github.com/solargate/grom/releases/tag/0.11.0
[0.10.0]: https://github.com/solargate/grom/releases/tag/0.10.0
[0.9.1]: https://github.com/solargate/grom/releases/tag/0.9.1
[0.9.0]: https://github.com/solargate/grom/releases/tag/0.9.0
[0.8.0]: https://github.com/solargate/grom/releases/tag/0.8.0
[0.7.3]: https://github.com/solargate/grom/releases/tag/0.7.3
[0.7.2]: https://github.com/solargate/grom/releases/tag/0.7.2
[0.7.1]: https://github.com/solargate/grom/releases/tag/0.7.1
[0.7.0]: https://github.com/solargate/grom/releases/tag/0.7.0
[0.6.0]: https://github.com/solargate/grom/releases/tag/0.6.0
[0.5.0]: https://github.com/solargate/grom/releases/tag/0.5.0
[0.4.1]: https://github.com/solargate/grom/releases/tag/0.4.1
[0.4.0]: https://github.com/solargate/grom/releases/tag/0.4.0
[0.3.0]: https://github.com/solargate/grom/releases/tag/0.3.0
[0.2.0]: https://github.com/solargate/grom/releases/tag/0.2.0
[0.1.0]: https://github.com/solargate/grom/releases/tag/0.1.0
