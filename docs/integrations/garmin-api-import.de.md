# Import aus Garmin Connect unter Android

Mit Ihrem persönlichen Garmin Connect API-Schlüssel können Sie aktuelle öffentliche Aktivitäten importieren. Die Android-App verbindet sich direkt mit Garmin und speichert den Schlüssel in den lokalen App-Einstellungen. Die Verbindung ist an Ihr Grom-Konto und Ihren Grom-Server gebunden.

## Verbinden und synchronisieren

1. Melden Sie sich bei [Garmin Connect an und erstellen Sie einen persönlichen API-Schlüssel](https://connect.garmin.com/app/settings/personalApiToken). Wählen Sie eine Gültigkeitsdauer und kopieren Sie den Schlüssel, sobald Garmin ihn anzeigt.
2. Öffnen Sie in Grom für Android **Integration → Externe Dienste → Garmin**, aktivieren Sie **Workouts aus Garmin importieren**, fügen Sie den Schlüssel ein und wählen Sie **Verbinden**.
3. Tippen Sie auf der Startseite auf **Trainings synchronisieren**. Standardmäßig prüft Grom die letzten 10 Aktivitäten. In den Garmin-Einstellungen können Sie einen Wert zwischen 1 und 200 festlegen. Die Schaltfläche synchronisiert alle aktivierten Quellen und zeigt das Ergebnis für jede Quelle an.

Grom beendet die Suche bei der ersten bereits aus Garmin importierten Aktivität. Es speichert die gefundenen Aktivitäten von der ältesten bis zur neuesten. So können Sie einen abgebrochenen Import wiederholen, solange die Aktivitäten im eingestellten Zeitraum liegen. Deaktivieren Sie den Schalter, um die Synchronisierung zu pausieren. **Trennen** entfernt den gespeicherten Schlüssel aus Grom. Wenn der Schlüssel abgelaufen ist oder widerrufen wurde, erstellen Sie einen neuen Schlüssel und verbinden Sie Garmin erneut.

## Welche Aktivitäten importiert werden

Grom importiert Aktivitäten, die bei Garmin ausdrücklich öffentlich sind. Zusammengefasste Multisport-Aktivitäten werden übersprungen. Einzelne öffentliche Aktivitäten lassen sich importieren, wenn sie in der Garmin-Liste erscheinen. Grom bevorzugt die originale FIT-Datei und verwendet ersatzweise eine eindeutig zuordenbare GPX-Datei. Wenn Garmin keinen unterstützten Track liefert, importiert Grom die Zusammenfassung. Bei einem Fehler beim Download oder Lesen des Tracks meldet Grom den Fehler, damit Sie es erneut versuchen können.

Originaltracks können genaue Standortdaten enthalten. Für importierte Workouts gelten die Freigaberegeln von Grom, einschließlich Föderation, sofern sie auf Ihrem Server aktiviert ist. Änderungen der Sichtbarkeit oder der Aktivität in Garmin wirken sich nicht auf bereits importierte Workouts in Grom aus.
