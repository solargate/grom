# Install and run

Install Grom from a GitHub release or run it with [Docker](#docker). The server binary includes the web UI. For public deployments, see [Configuration](configuration.md).

## Download from GitHub Releases

Pre-built packages are published with each [GitHub release](https://github.com/solargate/grom/releases):

| Asset | Contents |
|-------|----------|
| `grom-<version>-linux-amd64.tar.gz` | Server binary + `config-examples/` + `grom.service` |
| `grom-<version>-linux-arm64.tar.gz` | Server binary + `config-examples/` + `grom.service` |
| `grom-<version>-darwin-arm64.zip` | Server binary + `config-examples/` (Apple Silicon) |
| `grom-<version>-darwin-amd64.zip` | Server binary + `config-examples/` (Intel Mac) |
| `grom-<version>-windows-amd64.zip` | Server binary + `config-examples/` |

The same release also provides the Android client as `grom-<version>.apk`.

## Run

1. Download and extract the server archive for your operating system and CPU. Open a terminal in the extracted directory, where the binary and `config-examples/` are located.
2. Copy the local HTTP example to `config.yaml` and replace `auth.jwt_secret` with a long random secret.
3. Start the server with that file.

**Linux and macOS**

```bash
cp config-examples/config.dev.notls.yaml config.yaml
# Edit config.yaml and set auth.jwt_secret before starting.
./grom --config config.yaml
```

**Windows PowerShell**

```powershell
Copy-Item config-examples/config.dev.notls.yaml config.yaml
# Edit config.yaml and set auth.jwt_secret before starting.
.\grom.exe --config config.yaml
```

Open `http://localhost:8080/` in a browser. Register an account and sign in. The example uses HTTP and is intended for a local trial. Configure [TLS](configuration.md#tls-profiles) before exposing the server publicly.

Without `--config` (or `-c`), Grom looks for `config.yaml` in the current working directory. Relative storage paths are resolved from the binary directory.

An Android client can connect to the same instance from a device that can reach the server. Enter the server’s address as seen from that device. See [User overview](../user/overview.md) for server URL selection and sign-in. Swagger UI is available at `/api/docs/` on the running server.

## Run with Docker {#docker}

The [Grom image in GHCR](https://github.com/solargate/grom/pkgs/container/grom) supports `linux/amd64` and `linux/arm64`.

Create `config.yaml` in your installation directory with the settings below and replace `REPLACE_WITH_STRONG_SECRET` with a long random secret. The container runs as UID/GID `65532` and needs read access to the config. With the default Docker user mapping on Linux, run `sudo chgrp 65532 config.yaml` and `chmod 0640 config.yaml` to grant that access.

```yaml
server:
  port: 8080
  tls:
    mode: "off"
federation:
  enabled: false
auth:
  jwt_secret: "REPLACE_WITH_STRONG_SECRET"
storage:
  driver: bbolt
  location: /var/lib/grom/data
  temp_dir: /tmp/grom
```

### Docker Compose {#docker-compose}

Set `GROM_VERSION` in your Compose `.env` to the release version you want to run. Add the following service and named volume to the `compose.yaml` alongside `config.yaml`.

```yaml
services:
  grom:
    image: "ghcr.io/solargate/grom:${GROM_VERSION:?Set GROM_VERSION in .env}"
    init: true
    restart: unless-stopped
    ports:
      - "127.0.0.1:8080:8080"
    volumes:
      - type: bind
        source: ./config.yaml
        target: /etc/grom/config.yaml
        read_only: true
        bind:
          create_host_path: false
      - grom-data:/var/lib/grom

volumes:
  grom-data:
```

```bash
docker compose up -d grom
```

### `docker run` {#docker-run}

From the directory containing `config.yaml`, run the following commands. Replace `X.Y.Z` with a published image tag.

```bash
GROM_VERSION=X.Y.Z
docker run -d --name grom --init --restart unless-stopped \
  --publish 127.0.0.1:8080:8080 \
  --mount "type=bind,source=$PWD/config.yaml,target=/etc/grom/config.yaml,readonly" \
  --mount type=volume,source=grom-data,target=/var/lib/grom \
  "ghcr.io/solargate/grom:${GROM_VERSION}"
```

### Verify and upgrade {#docker-verify}

Open `http://127.0.0.1:8080/` to use the local instance. For public access, configure [TLS](configuration.md#tls-profiles). Federation requires `server.tls.mode` to be `static` or `autocert` inside Grom.

```bash
curl -fsS http://127.0.0.1:8080/api/v1/server-info
```

Before an upgrade, stop Grom and [back up](backup-restore.md) the configuration and the data in `grom-data`. For Compose, update `GROM_VERSION` in `.env` and run `docker compose up -d grom`. For `docker run`, remove the stopped container with `docker rm grom`, then repeat the launch command with the new version and the same named volume.

## Run as a systemd service {#systemd}

On Linux with systemd, open a terminal in the extracted release directory containing `grom` and `grom.service`. For a new installation, create the service account and install the files. If your distribution puts `nologin` elsewhere, use that path in `useradd`.

```bash
sudo useradd --system --user-group --home-dir /var/lib/grom --no-create-home --shell /usr/sbin/nologin grom
sudo install -o root -g root -m 0755 grom /usr/local/bin/grom
sudo install -o root -g root -m 0644 grom.service /etc/systemd/system/grom.service
sudo install -d -o root -g grom -m 0750 /etc/grom
sudo install -o root -g grom -m 0640 config-examples/config.prod.notls.yaml /etc/grom/config.yaml
sudoedit /etc/grom/config.yaml
```

Set `auth.jwt_secret` to a long random secret and replace the `storage` section with the following settings. systemd creates `/var/lib/grom` for the service, and Grom creates the subdirectories.

```yaml
storage:
  driver: bbolt
  location: /var/lib/grom/data
  temp_dir: /var/lib/grom/tmp
```

Use the HTTP configuration for a local check. Grom listens on all interfaces, so restrict access to port 8080 during the check and configure [TLS](configuration.md#tls-profiles) before making the server public.

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now grom
systemctl status grom
sudo journalctl -u grom -f
```

Press `Ctrl+C` to exit the log view, then run `curl -fsS http://localhost:8080/api/v1/server-info` to check that Grom responds.

### TLS and ports below 1024

For `autocert`, follow the [TLS configuration](configuration.md#tls-profiles), keep the absolute storage paths above, and set `server.tls.autocert.cache_dir` to `/var/lib/grom/acme-cache`. The built-in `autocert` listener uses port 80 for ACME and port 443 for HTTPS by default. To use these ports or any other port below 1024, run `sudo systemctl edit grom` and add this drop-in.

```ini
[Service]
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
```

Run `sudo systemctl restart grom` after changing the configuration or drop-in. With static TLS, ensure `grom` can read the certificate and key at their configured absolute paths.

### Switch an existing server or upgrade

- **Switch from a manual launch.** Stop the old process and [back up](backup-restore.md) its configuration and data. Install the service files as above and use your existing configuration in `/etc/grom/config.yaml` with the permissions shown above. Keep the existing storage driver and secrets. Set absolute paths for storage, temporary files, any custom bbolt database, and TLS files or ACME cache. Resolve old relative paths against the old binary’s directory. Copy the data into the configured locations and give `grom` access to it. For writable locations outside `/var/lib/grom`, create the directories and grant `grom` write access. Before starting, use `sudo systemctl edit grom` and add their paths with `ReadWritePaths=` under `[Service]`.
- **Upgrade the service.** Run `sudo systemctl stop grom` and [back up](backup-restore.md) the server. From the new release directory, repeat the `install` commands for the binary and unit. Keep your configuration, drop-ins, and data. Run `sudo systemctl daemon-reload` and `sudo systemctl start grom`, then check the status and journal.

## Next steps

- Choose a TLS profile and storage driver (`bbolt` for normal installs; `file` is mainly for tests / tiny instances) — [Configuration](configuration.md)
- Back up your server data and test recovery — [Backup and restore](backup-restore.md)
- Optionally enable password reset email (`mailer` + `auth.reset.public_base_url`) — [Configuration — Mailer and password reset](configuration.md#mailer-and-password-reset)
- Optionally enable ALTCHA captcha on register/login/forgot (`auth.captcha.enabled`) — [Configuration — Auth captcha](configuration.md#auth-captcha-altcha)
- Generate self-signed certs for local HTTPS — `grom gencerts` (see TLS section in configuration)
- Product tour for the client — [User overview](../user/overview.md)
- API reference in the browser — `/api/docs/` on the running server

## Build from source

### Requirements

- Go 1.26+
- Flutter SDK `>=3.4.0 <4.0.0` (for the embedded web UI and Android builds)
- Python 3 (MkDocs docs site and `server-catalog.yaml` tooling; `make web` / `make android-*` regenerate the catalog)
- Make

### Build

From the repository root:

```bash
make grom    # swagger + Flutter web + Go binary → cmd/grom/grom
make test    # Go and Flutter tests
make cli     # Go binary only (no Flutter web rebuild)
make web     # Flutter web → internal/web/dist
```

Other useful targets: `make apidoc` (regenerate OpenAPI), `make catalog` (server catalog Dart), `make android-apk`, `make clean`.

After the build, enter `cmd/grom` and follow the [run steps](#run) using the binary and configuration examples in that directory.
