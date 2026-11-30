# Configuration

Grom is configured with a YAML file. By default it looks for `config.yaml` in the current working directory. Pass `--config` (or `-c`) to use another path.

- Example profiles: [`cmd/grom/config-examples/`](https://github.com/solargate/grom/tree/master/cmd/grom/config-examples)
- Every field with comments: [`config.full.yaml`](https://github.com/solargate/grom/blob/master/cmd/grom/config-examples/config.full.yaml)

**Required:** `auth.jwt_secret` — a long random secret used to sign JWT access tokens.

## Common settings

| Area | What to set |
|------|-------------|
| `server.port` / `server.tls` | Listen ports and TLS mode (`off`, `static`, or `autocert`) |
| `server.registration` | Registration mode: `open` (default), `closed`, or `invite` |
| `storage.driver` / `location` / `temp_dir` | `file` (default; tests / tiny instances) or `bbolt` (recommended for normal installs); data root and temp dirs |
| `storage.bbolt.path` | Optional path to `grom.db` when using bbolt (default: `{location}/grom.db`) |
| `federation.enabled` / `federation.domain` | ActivityPub; requires HTTPS |
| `federation.authorized_fetch` | Require HTTP Signatures on ActivityPub GETs (default **true**); `GET /actor` stays public |
| `auth.reset` / `mailer` | Password reset email (`public_base_url`, SMTP or log driver) |
| `auth.captcha` | Optional ALTCHA PoW on register/login/forgot (`enabled`, optional `hmac_secret` / `cost` / `expires_seconds`) |
| Push (built-in) | VAPID keys auto-created under `{storage.location}/notifications/`; no config toggle |
| `logging.level` / `logging.format` | `debug`/`info`/`warn`/`error`; `text` (dev) or `json` (prod). Defaults: `info` + `json`. Gin framework debug output (`[GIN-debug]`) is enabled only when `logging.level` is `debug`; otherwise Gin runs in release mode |

Relative paths in `storage.*`, `server.tls.cert_file` / `key_file`, `server.tls.autocert.cache_dir`, and `federation.ca_cert_file` are resolved against the directory of the `grom` binary (absolute paths are used as-is).

## TLS profiles

| Profile | Config file | `tls.mode` | Federation |
|---------|-------------|------------|------------|
| Dev, HTTP only | `config.dev.notls.yaml` | `off` | disabled |
| Dev, self-signed TLS | `config.dev.tls.yaml` | `static` | enabled |
| Prod, HTTP only | `config.prod.notls.yaml` | `off` | disabled |
| Prod, Let's Encrypt | `config.prod.tls.yaml` | `autocert` | enabled |

**Dev with static TLS** — generate certificates, then run:

```bash
cd cmd/grom
go run . gencerts --ip 192.168.1.251 --domain 192.168.1.251
go run . --config config-examples/config.dev.tls.yaml
```

For federation between local instances, set `federation.tls_insecure_skip_verify: true` and optionally `federation.ca_cert_file` to trust your dev CA.

**Production with autocert** — needs a public DNS name in `federation.domain` (hostname only), ports **80** and **443** reachable from the internet. ACME certificates are cached under `acme-cache` next to the grom binary by default (override with `server.tls.autocert.cache_dir`; use an absolute path if the binary lives under a system directory like `/usr/bin`):

```bash
go run . --config config-examples/config.prod.tls.yaml
```

Notes:

- Federation requires HTTPS (`tls.mode: static` or `autocert`). It cannot run with `tls.mode: off`.
- With federation enabled, likes on remote workouts are delivered as ActivityPub `Like` / `Undo`, and comments as `Create`/`Delete` Note (`inReplyTo`); local workouts accept incoming likes and comments from other instances. Same-instance likes and comments work without federation. Account deletion (`DELETE /api/v1/auth/me`) delivers a `Delete` of the local actor to known remote inboxes (best-effort) before wiping local data; the inbox applies remote actor `Delete` by purging that owner’s federated cache for the recipient.
- Server-to-server requests use **HTTP Signatures** (draft cavage-12, RSA-SHA256): outbound activities are signed; inbound `POST` to user and shared inboxes must present a valid signature. Outbound actor/key fetches are signed as the instance actor (`GET /actor`). When `federation.authorized_fetch` is true (default), ActivityPub GETs for user actors and outboxes also require a signature (`Vary: Signature`). Set `authorized_fetch: false` only for local debugging between trusted instances.
- Grom user actors also advertise a weekly workout statistics endpoint. It follows the same Authorized Fetch setting as the outbox and serves 12 weeks of totals for workouts on that server.
- Legacy configs with `server.tls.enabled: true` (and no `mode`) are treated as `mode: static`.

## Registration

The `server.registration` setting controls whether new users can sign up:

| Value | Behavior |
|-------|----------|
| `open` | Anyone can register (default) |
| `closed` | Registration is disabled; the API returns 403 |
| `invite` | Registration by invitation only (invite mechanism is not yet implemented; the API returns 403) |

The current mode is exposed via `GET /api/v1/server-info` in the `registration` field, so clients can adapt the UI before the user attempts to register.

## Storage drivers

`file` is fine for tests and very small instances (YAML metadata on disk is easy to inspect). For a normal or production install, prefer `bbolt` — metadata lives in a Bolt DB while tracks, photos, and other blobs stay on the filesystem.

| Driver | Metadata | Charts (speed / heart rate / cadence) | Workout likes / comments | Blobs (tracks, photos, avatars, keys) |
|--------|----------|-----------------------------|--------------------------|----------------------------------------|
| `file` (default) | YAML under `storage.location` (`users.yaml`, per-user `equipment.yaml`, `profile.yaml`, workout YAML, …) | `speed-chart.json`, `heartrate-chart.json`, and `cadence-chart.json` in each workout dir | `likes.yaml` and `comments.yaml` next to each local workout; federated like/comment cache and outbox activity IDs under the viewer’s `federation/` tree | Same tree |
| `bbolt` | JSON in `{location}/grom.db` (or `storage.bbolt.path`); includes `user_profiles` bucket for UI preferences | Packed binary values in bbolt buckets `speed_charts` / `fed_speed_charts`, `heart_rate_charts` / `fed_heart_rate_charts`, and `cadence_charts` / `fed_cadence_charts` (federated inbox) | Buckets `workout_likes`, `fed_workout_likes`, `like_activities`, `workout_comments`, `fed_workout_comments`, and `comment_activities` | Same filesystem layout under `storage.location` |

`postgres` is reserved in config but not implemented.

The private profile stores the workout count and a `workouts` section grouped by UTC start date. Each entry records the sport, duration in seconds, and distance in meters when available. Grom updates these statistics when a workout is saved, edited, or deleted. A missing section is rebuilt from saved workout metadata on the next profile read or workout change. Storage migration rebuilds these statistics for the destination, and `--verify` checks the stored result.

[Back up the server](backup-restore.md) before switching drivers, then keep it stopped during migration. Both drivers use the same on-disk tracks, photos, avatars, and keys.

| Copied by `migrate-storage` | Not copied |
|-----------------------------|------------|
| Users, profiles, equipment, workouts | Password-reset tokens (short-lived; in-flight reset links become invalid) |
| Follows, federation followers, federated inbox authors/workouts | Blob files (tracks, photos, avatars, keys) — shared on disk |
| Local/federated likes and comments + outbound activity ids | Temp Strava jobs / in-memory captcha state |
| Speed, heart-rate, and cadence charts (format conversion) | |
| Personal access tokens (PAT) and push subscriptions | |

```bash
grom migrate-storage --config config.yaml --from file --to bbolt --verify
# then set storage.driver: bbolt and restart
grom migrate-storage --config config.yaml --from bbolt --to file --verify
```

`--verify` checks record keys and content, including chart data at the precision of the bbolt format. A migration to bbolt builds the database beside the destination and replaces it after copying and any requested verification succeed. When targeting `file`, migration writes directly to the target tree and a failure can leave partial changes. Change `storage.driver` and restart only after migration succeeds.

Use `--dry-run` to count records without writing, and `--force` to overwrite an existing bbolt database.

Password-reset tokens (`reset_tokens.yaml` / bbolt `reset_tokens`) are short-lived and are **not** copied by migrate-storage; in-flight reset links become invalid after a migrate. Legacy plain-text Like activity ids (without `object_id`) are reconstructed via federated inbox and, when `federation.domain` is set, local workout object URLs.

## Mailer and password reset

Outbound email is optional. When `mailer.driver` is `off` (default), password reset is disabled and `GET /api/v1/server-info` reports `password_reset_enabled: false`.

| Setting | Purpose |
|---------|---------|
| `auth.reset.public_base_url` | Base URL embedded in reset links (no trailing slash). Required when mailer is on. |
| `auth.reset.token_ttl_minutes` | Token lifetime (default `60`) |
| `mailer.driver` | `off`, `log` (write to server log — useful in dev), or `smtp` |
| `mailer.from` | Sender address |
| `mailer.smtp.host` / `port` | SMTP relay (required when `driver` is `smtp`). Common ports: `587` (STARTTLS), `465` (implicit TLS) |
| `mailer.smtp.username` / `password` | Optional SMTP credentials |
| `mailer.smtp.encryption` | `starttls` (default; also default for port 587), `tls` (default when port is `465`), or `none` |

There is **no** local MTA / `sendmail` dependency: the process speaks SMTP (via [go-mail](https://github.com/wneessen/go-mail)) to an external provider (Gmail app password, SES, Mailgun, etc.) or logs the message when `driver: log`.

Password-reset endpoints use an in-memory fixed-window rate limiter (15-minute window): forgot — 10 requests per client IP and 3 per email; confirm reset — 20 per client IP. Limits use Gin’s `ClientIP()` (honors `X-Forwarded-For` / `X-Real-IP` when present). Grom does not yet expose a trusted-proxies setting, so treat forwarded headers as untrusted unless your reverse proxy strips or overwrites them.

## Push notifications (likes, comments, and followers)

Push is **always built in** (no config toggle). On first start the server creates a Web Push VAPID key pair under `{storage.location}/notifications/vapid.json` and exposes the public key on `GET /api/v1/server-info` as `vapid_public_key`.

| Piece | Behavior |
|-------|----------|
| Delivery | Standard Web Push (RFC 8291) to each device subscription registered by the Android client |
| Events | New like or comment on a **local** workout notifies the **owner** (including likes/comments from federated remotes). A new **follower** (local follow or inbound ActivityPub `Follow`) notifies the target user. The owner is never notified about their own actions |
| API | `POST /api/v1/notifications/push` and `DELETE /api/v1/notifications/push/{installationId}` (JWT only). Multiple devices per user are supported |
| Storage | Subscriptions are stored with the chosen storage driver and copied by `grom migrate-storage`. Account deletion removes them. VAPID keys live on disk under `storage.location` and are shared across drivers |
| Client | Android uses UnifiedPush (optional external distributor such as ntfy, or the embedded FCM distributor in Play builds). Text is localized on the device; likes and comments collapse per workout in the system notification shade; new-follower alerts do not collapse |

Operators do **not** need a Firebase project or Google credentials for the server. Play Store builds of the official Android app may use Google Play Services only as a push transport on the device.

Example (production SMTP on port 587):

```yaml
auth:
  jwt_secret: "..."
  reset:
    public_base_url: "https://grom.example.com"
mailer:
  driver: smtp
  from: "Grom <noreply@grom.example.com>"
  smtp:
    host: smtp.example.com
    port: 587
    username: "apikey"
    password: "secret"
    encryption: starttls
```

## Auth captcha (ALTCHA)

Optional self-hosted [ALTCHA](https://altcha.org/) proof-of-work captcha (no third-party service or API keys). When `auth.captcha.enabled` is `true`:

- **Protected:** `POST /api/v1/auth/register`, `/auth/login`, and `/auth/password/forgot` — request body must include a solved `altcha` payload (base64 JSON).
- **Not protected:** `POST /api/v1/auth/password/reset` (token from the email link is enough).
- **Challenge:** `GET /api/v1/captcha/challenge` returns a PoW challenge (`200`). When captcha is off → `404`; when the IP hits the challenge rate limit → `429` with `Retry-After`.
- **Client discovery:** `GET /api/v1/server-info` includes `captcha_enabled`. The Flutter web/Android UI shows an **I'm not a robot** checkbox and solves the challenge locally before submit.

| Setting | Purpose |
|---------|---------|
| `auth.captcha.enabled` | Require captcha on register/login/forgot. Default: `false`. |
| `auth.captcha.hmac_secret` | HMAC key for challenge signatures. Optional; when empty, `auth.jwt_secret` is used. Prefer a dedicated secret in production if you rotate JWT independently. |
| `auth.captcha.cost` | PBKDF2 iteration cost for PoW. Default: `1000`. Higher values cost more CPU on the client. |
| `auth.captcha.expires_seconds` | Challenge lifetime in seconds. Default: `300`. |

Challenge issuance is rate-limited in memory (60 requests per client IP per 15-minute window). Solved payloads are single-use until expiry (replay rejected). Rate limits and the replay store are process-local — they reset on restart and are not shared across multiple Grom processes; for multi-instance deploys, terminate TLS/rate-limit at a single reverse proxy or keep captcha off until sticky sessions / shared store exist.

Client IP resolution matches password reset: Gin’s `ClientIP()` (honors `X-Forwarded-For` / `X-Real-IP` when present). Without a trusted reverse proxy that overwrites those headers, treat them as untrusted.

Verification failures return `400` with messages such as `captcha is required`, `invalid captcha`, `captcha expired`, or `captcha already used`.

Example:

```yaml
auth:
  jwt_secret: "..."
  captcha:
    enabled: true
    # hmac_secret: "optional-separate-secret"
    cost: 1000
    expires_seconds: 300
```

## See also

- [Install and run](install.md)
- [Strava bulk import](../integrations/strava-bulk-import.md) (`storage.temp_dir`)
