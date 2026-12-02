# Dokumentation

> **Grom — ein freies Trainings-Ökosystem: Ihr Server, Ihre Communities, offener Code.**

Grom soll ein vollständig freies Ökosystem für Sportlerinnen, Sportler und Ambitionierte sein: Betreiben Sie einen Server für sich oder jede Community, behalten Sie Workouts auf Infrastruktur, die Sie kontrollieren, und tauschen Sie Aktivitäten optional über Föderation zwischen Communities aus. Grom bleibt offen für Integrationen mit verfügbaren Sport-Diensten und Formaten — und als Open Source, damit jede und jeder mitgestalten kann. Ausführlicher: [Über das Projekt](about.md).

Grom ist ein self-hosted Trainings-Tracker mit optionaler ActivityPub-Föderation. Erfassen oder importieren Sie Workouts, verwalten Sie Ausrüstung, folgen Sie anderen Sportlern (lokal oder föderiert), liken und kommentieren Sie Aktivitäten und browsen Sie einen Social Feed — auf Infrastruktur, die Sie kontrollieren.

Der Server ist eine einzelne Go-Binary; der Flutter-Client erscheint als eingebettete Web-UI und als Android-App.

## Funktionen

- **Workouts** — Aktivitäten mit Stats, Notizen, Medien und Kartenvorschauen erstellen und bearbeiten
- **GPS-Tracks** — GPX und FIT importieren; Live-Aufzeichnung auf Android
- **Ausrüstung** — Fahrräder, Schuhe und anderes Gear, verknüpft mit Workouts
- **Social Feed** — Nutzern folgen und ihre Workouts in einer Timeline sehen
- **Likes** — fremde Aktivitäten liken, Zähler und Likes-Liste; föderierte `Like` / `Undo` bei aktiviertem ActivityPub
- **Kommentare** — eigene und fremde Aktivitäten kommentieren (hinzufügen/auflisten/löschen); föderierte `Create`/`Delete` Note bei aktiviertem ActivityPub
- **Föderation** — optionales ActivityPub, damit Instanzen sich netzwerkweit folgen können
- **Strava-Import** — Massenimport eines Strava-Datenexport-ZIP; unter Android optional Sync neuer Aktivitäten über die eigene Strava-API-App
- **Garmin-Import** — aktuelle öffentliche Garmin-Connect-Aktivitäten unter Android mit eigenem persönlichem API-Schlüssel synchronisieren
- **Tracks importieren** — Multi-Select GPX/FIT über den System-Dateidialog (Web und Android)
- **API-Token** — persönliche Zugriffstoken mit Scopes (`grom_pat_…`) für Workouts und Ausrüstung
- **Clients** — dieselbe Flutter-UI im Browser (vom Server ausgeliefert) und als Android-APK
- **Sprachen** — Englisch, Russisch und Deutsch in der Flutter-UI

![Workout-Liste](screenshots/workout-list.jpg){ width="250" }
![Live-Aufzeichnung](screenshots/workout-record.jpg){ width="250" }
![Ausrüstung](screenshots/equipment.jpg){ width="250" }
{: align="center" }

Tour durch die Bildschirme: [Benutzerüberblick](user/overview.md). Installieren und starten: [Installation und Start](admin/install.md). Quellcode und Quick Start: [Repository-README](https://github.com/solargate/grom#readme).

## So wird's gemacht… {#how-to}

### Über das Projekt

| Ziel | Seite |
|------|-------|
| Warum es Grom gibt und welche Grundsätze das Projekt leiten | [Über das Projekt](about.md) |

### Benutzer

| Ziel | Seite |
|------|-------|
| Sehen, was der Client kann (Workouts, Likes, Kommentare, Aufzeichnung, Ausrüstung) | [Benutzerüberblick](user/overview.md) |
| Ein vergessenes Passwort zurücksetzen (wenn der Betreiber E-Mail aktiviert) | [Überblick — Anmeldung und Passwort-Reset](user/overview.md#anmeldung-und-passwort-reset) |
| Anmelden / registrieren, wenn die Instanz Captcha aktiviert | [Überblick — Anmeldung und Passwort-Reset](user/overview.md#anmeldung-und-passwort-reset) |
| Eine öffentliche Instanz in Android wählen oder die eigene listen | [Freigegebene Grom-Server](user/approved-servers.md) |
| Grom im Browser nutzen (gleiche UI wie Android) | Basis-URL des Servers nach der [Installation](admin/install.md) öffnen; siehe [Benutzerüberblick](user/overview.md) |
| Einen Strava-Export importieren (UI + Importverhalten) | [Strava-Massenimport](integrations/strava-bulk-import.md) |
| Aktuelle Strava-Aktivitäten per API synchronisieren (Android, eigene Credentials) | [Strava-API-Import](integrations/strava-api-import.md) |
| Öffentliche Garmin-Connect-Aktivitäten unter Android importieren | [Garmin-Connect-Import](integrations/garmin-api-import.md) |
| GPX/FIT-Tracks über den System-Dateidialog importieren | [Tracks importieren](integrations/import-tracks.md) |
| API-Token für Skripte und externe Apps erstellen | [Grom-API-Token](user/grom-api-tokens.md) |
| Mein Konto löschen | [Grom-Konto löschen](user/delete-account.md) |

### Administration

| Ziel | Seite |
|------|-------|
| Server installieren und starten | [Installation und Start](admin/install.md) |
| TLS, Speicher, Föderation, Logging, Mailer / Passwort-Reset, Captcha konfigurieren | [Konfiguration](admin/configuration.md) |
| Serverdaten sichern und wiederherstellen | [Sicherung und Wiederherstellung](admin/backup-restore.md) |

### Referenz

| Thema | Seite |
|-------|-------|
| Strava-ZIP-Spaltenzuordnung und Importverhalten | [Strava-Massenimport](integrations/strava-bulk-import.md) |
| Strava-API-Sync unter Android (eigene Client-ID/Secret) | [Strava-API-Import](integrations/strava-api-import.md) |
| Multi-Datei-GPX/FIT-Import (Client) | [Tracks importieren](integrations/import-tracks.md) |
| Vollständige annotierte Konfiguration | [`config.full.yaml`](https://github.com/solargate/grom/blob/master/cmd/grom/config-examples/config.full.yaml) |
| HTTP-API (Swagger UI) | Auf dem laufenden Server: `/api/docs/` (z. B. `http://localhost:8080/api/docs/`); OpenAPI-Quellen unter [`api/docs/`](https://github.com/solargate/grom/tree/master/api/docs) |
| Datenschutzrichtlinie | [Privacy Policy](privacy.md) |
