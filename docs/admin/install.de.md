# Installation und Start

Installieren Sie Grom aus einem GitHub-Release oder starten Sie es mit [Docker](#docker). Die Weboberfläche ist in der Server-Binärdatei enthalten. Einstellungen für öffentlich erreichbare Server finden Sie unter [Konfiguration](configuration.md).

<a id="download-von-github-releases"></a>

## Download von GitHub Releases {#download-from-github-releases}

Vorgefertigte Pakete erscheinen mit jedem [GitHub-Release](https://github.com/solargate/grom/releases):

| Asset | Inhalt |
|-------|--------|
| `grom-<version>-linux-amd64.tar.gz` | Server-Binary + `config-examples/` + `grom.service` |
| `grom-<version>-linux-arm64.tar.gz` | Server-Binary + `config-examples/` + `grom.service` |
| `grom-<version>-darwin-arm64.zip` | Server-Binary + `config-examples/` (Apple Silicon) |
| `grom-<version>-darwin-amd64.zip` | Server-Binary + `config-examples/` (Intel Mac) |
| `grom-<version>-windows-amd64.zip` | Server-Binary + `config-examples/` |

Dasselbe Release enthält auch den Android-Client als `grom-<version>.apk`.

<a id="start"></a>

## Starten {#run}

1. Laden Sie das Serverarchiv für Ihr Betriebssystem und Ihre Prozessorarchitektur herunter und entpacken Sie es. Öffnen Sie ein Terminal im entpackten Verzeichnis mit der Binärdatei und `config-examples/`.
2. Kopieren Sie die Vorlage für lokales HTTP nach `config.yaml` und setzen Sie einen langen, zufälligen Wert für `auth.jwt_secret`.
3. Starten Sie den Server mit dieser Datei.

**Linux und macOS**

```bash
cp config-examples/config.dev.notls.yaml config.yaml
# Vor dem Start auth.jwt_secret in config.yaml setzen.
./grom --config config.yaml
```

**Windows PowerShell**

```powershell
Copy-Item config-examples/config.dev.notls.yaml config.yaml
# Vor dem Start auth.jwt_secret in config.yaml setzen.
.\grom.exe --config config.yaml
```

Öffnen Sie `http://localhost:8080/` im Browser. Registrieren Sie ein Konto und melden Sie sich an. Das Beispiel verwendet HTTP für einen lokalen Test. Richten Sie [TLS](configuration.md#tls-profiles) ein, bevor Sie den Server öffentlich erreichbar machen.

Ohne `--config` (oder `-c`) sucht Grom nach `config.yaml` im aktuellen Arbeitsverzeichnis. Relative Speicherpfade beziehen sich auf das Verzeichnis der Binärdatei.

Der Android-Client kann sich mit derselben Instanz verbinden, wenn der Server vom Gerät aus erreichbar ist. Geben Sie die aus Sicht des Geräts erreichbare Adresse ein. Die Wahl der Serveradresse und die Anmeldung beschreibt der [Benutzerüberblick](../user/overview.md). Die Swagger-Oberfläche finden Sie auf dem laufenden Server unter `/api/docs/`.

## Mit Docker starten {#docker}

Das [Grom-Image in GHCR](https://github.com/solargate/grom/pkgs/container/grom) unterstützt `linux/amd64` und `linux/arm64`.

Erstellen Sie `config.yaml` im Installationsverzeichnis mit den folgenden Einstellungen und ersetzen Sie `REPLACE_WITH_STRONG_SECRET` durch einen langen, zufälligen Wert. Der Container läuft mit UID/GID `65532` und benötigt Lesezugriff auf die Konfiguration. Unter Linux mit der Standard-Benutzerzuordnung von Docker gewähren Sie der Gruppe diesen Zugriff mit `sudo chgrp 65532 config.yaml` und `chmod 0640 config.yaml`.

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

Setzen Sie `GROM_VERSION` in der `.env`-Datei für Compose auf die gewünschte Release-Version. Fügen Sie den folgenden Dienst und das benannte Volume in `compose.yaml` neben `config.yaml` ein.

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

Führen Sie die folgenden Befehle im Verzeichnis mit `config.yaml` aus. Ersetzen Sie `X.Y.Z` durch einen veröffentlichten Image-Tag.

```bash
GROM_VERSION=X.Y.Z
docker run -d --name grom --init --restart unless-stopped \
  --publish 127.0.0.1:8080:8080 \
  --mount "type=bind,source=$PWD/config.yaml,target=/etc/grom/config.yaml,readonly" \
  --mount type=volume,source=grom-data,target=/var/lib/grom \
  "ghcr.io/solargate/grom:${GROM_VERSION}"
```

### Prüfen und aktualisieren {#docker-verify}

Öffnen Sie `http://127.0.0.1:8080/`, um die lokale Instanz zu nutzen. Richten Sie für öffentlichen Zugriff [TLS](configuration.md#tls-profiles) ein. Für die Föderation muss `server.tls.mode` in Grom auf `static` oder `autocert` stehen.

```bash
curl -fsS http://127.0.0.1:8080/api/v1/server-info
```

Stoppen Sie Grom vor einem Update und [sichern Sie](backup-restore.md) die Konfiguration und die Daten in `grom-data`. Ändern Sie bei Compose `GROM_VERSION` in `.env` und führen Sie `docker compose up -d grom` aus. Bei `docker run` entfernen Sie den gestoppten Container mit `docker rm grom` und wiederholen den Startbefehl mit der neuen Version und demselben benannten Volume.

## Als systemd-Dienst starten {#systemd}

Öffnen Sie unter Linux mit systemd ein Terminal im entpackten Release-Verzeichnis, das `grom` und `grom.service` enthält. Legen Sie bei einer Neuinstallation das Dienstkonto an und installieren Sie die Dateien. Liegt `nologin` in Ihrer Distribution an einem anderen Ort, passen Sie den Pfad im Befehl `useradd` an.

```bash
sudo useradd --system --user-group --home-dir /var/lib/grom --no-create-home --shell /usr/sbin/nologin grom
sudo install -o root -g root -m 0755 grom /usr/local/bin/grom
sudo install -o root -g root -m 0644 grom.service /etc/systemd/system/grom.service
sudo install -d -o root -g grom -m 0750 /etc/grom
sudo install -o root -g grom -m 0640 config-examples/config.prod.notls.yaml /etc/grom/config.yaml
sudoedit /etc/grom/config.yaml
```

Setzen Sie `auth.jwt_secret` auf einen langen Zufallswert und ersetzen Sie den Abschnitt `storage` durch die folgenden Einstellungen. systemd legt `/var/lib/grom` für den Dienst an. Grom erstellt die Unterverzeichnisse.

```yaml
storage:
  driver: bbolt
  location: /var/lib/grom/data
  temp_dir: /var/lib/grom/tmp
```

Verwenden Sie die HTTP-Konfiguration für einen lokalen Test. Grom lauscht auf allen Netzwerkschnittstellen. Beschränken Sie daher während des Tests den Zugriff auf Port 8080 und richten Sie [TLS](configuration.md#tls-profiles) ein, bevor Sie den Server öffentlich erreichbar machen.

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now grom
systemctl status grom
sudo journalctl -u grom -f
```

Beenden Sie die Logansicht mit `Ctrl+C` und prüfen Sie mit `curl -fsS http://localhost:8080/api/v1/server-info`, ob Grom antwortet.

### TLS und Ports unter 1024

Richten Sie für `autocert` [TLS](configuration.md#tls-profiles) ein, behalten Sie die absoluten Speicherpfade von oben bei und setzen Sie `server.tls.autocert.cache_dir` auf `/var/lib/grom/acme-cache`. Die integrierte `autocert`-Funktion verwendet Port 80 für ACME und standardmäßig Port 443 für HTTPS. Für diese oder andere Ports unter 1024 führen Sie `sudo systemctl edit grom` aus und fügen Sie die folgenden Einstellungen hinzu.

```ini
[Service]
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
```

Führen Sie `sudo systemctl restart grom` aus, nachdem Sie die Konfiguration oder die Diensteinstellungen geändert haben. Stellen Sie bei statischem TLS sicher, dass `grom` das Zertifikat und den Schlüssel an den konfigurierten absoluten Pfaden lesen kann.

### Bestehenden Server umstellen oder aktualisieren

- **Vom manuellen Start umstellen.** Beenden Sie den bisherigen Prozess und [sichern Sie](backup-restore.md) Konfiguration und Daten. Installieren Sie die Dienstdateien wie oben beschrieben und verwenden Sie Ihre bestehende Konfiguration in `/etc/grom/config.yaml` mit den oben angegebenen Berechtigungen. Behalten Sie den Speichertreiber und Ihre geheimen Zugangsdaten bei. Verwenden Sie absolute Pfade für Datenspeicher, temporäre Dateien, eine gegebenenfalls separat abgelegte bbolt-Datenbank sowie TLS-Dateien oder den ACME-Cache. Lösen Sie bisherige relative Pfade ausgehend vom Verzeichnis der alten Binärdatei auf. Kopieren Sie die Daten an die konfigurierten Speicherorte und geben Sie `grom` Zugriff. Legen Sie benötigte Verzeichnisse außerhalb von `/var/lib/grom` vor dem Start an, geben Sie `grom` Schreibrechte und tragen Sie die Pfade mit `ReadWritePaths=` unter `[Service]` über `sudo systemctl edit grom` ein.
- **Dienst aktualisieren.** Führen Sie `sudo systemctl stop grom` aus und [sichern Sie](backup-restore.md) den Server. Wiederholen Sie die `install`-Befehle für die Binärdatei und die Dienstdatei aus dem neuen Release-Verzeichnis. Behalten Sie Ihre Konfiguration, zusätzlichen systemd-Einstellungen und Daten bei. Führen Sie `sudo systemctl daemon-reload` und `sudo systemctl start grom` aus und prüfen Sie anschließend den Status und das Journal.

## Nächste Schritte

- TLS-Profil und Speicher-Treiber wählen (`bbolt` für normale Installationen; `file` vor allem für Tests / winzige Instanzen) — [Konfiguration](configuration.md)
- Sichern Sie die Serverdaten und testen Sie die Wiederherstellung — [Sicherung und Wiederherstellung](backup-restore.md)
- Optional Passwort-Reset per E-Mail aktivieren (`mailer` + `auth.reset.public_base_url`) — [Konfiguration — Mailer und Passwort-Reset](configuration.md#mailer-und-passwort-reset)
- Optional ALTCHA-Captcha bei Registrierung/Login/„vergessen“ aktivieren (`auth.captcha.enabled`) — [Konfiguration — Auth-Captcha](configuration.md#auth-captcha-altcha)
- Selbstsignierte Zertifikate für lokales HTTPS erzeugen — `grom gencerts` (siehe TLS-Abschnitt in der Konfiguration)
- Produkt-Tour für den Client — [Benutzerüberblick](../user/overview.md)
- API-Referenz im Browser — `/api/docs/` auf dem laufenden Server

<a id="aus-dem-quellcode-bauen"></a>

## Aus dem Quellcode bauen {#build-from-source}

### Voraussetzungen

- Go 1.26+
- Flutter SDK `>=3.4.0 <4.0.0` (für die eingebettete Web-UI und Android-Builds)
- Python 3 (MkDocs-Dokumentationssite und `server-catalog.yaml`-Tooling; `make web` / `make android-*` erzeugen den Katalog neu)
- Make

### Build

Aus dem Repository-Root:

```bash
make grom    # swagger + Flutter web + Go-Binary → cmd/grom/grom
make test    # Go- und Flutter-Tests
make cli     # nur Go-Binary (ohne Flutter-Web-Rebuild)
make web     # Flutter web → internal/web/dist
```

Weitere nützliche Targets: `make apidoc` (OpenAPI neu erzeugen), `make catalog` (Server-Katalog-Dart), `make android-apk`, `make clean`.

Wechseln Sie nach dem Build nach `cmd/grom` und folgen Sie der [Startanleitung](#run) mit der Binärdatei und den Konfigurationsbeispielen aus diesem Verzeichnis.
