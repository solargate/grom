# Garmin Connect import on Android

Use your own Garmin Connect Personal API key to import recent public activities. The Android app contacts Garmin directly and keeps the key in the app’s local settings. The connection is specific to your Grom account and server.

## Connect and sync

1. Sign in to [Garmin Connect and create a Personal API key](https://connect.garmin.com/app/settings/personalApiToken). Choose an expiration date and copy the key when Garmin displays it.
2. In Grom for Android, open **Integration → External services → Garmin**, enable **Import workouts from Garmin**, paste the key and select **Connect**.
3. On **Home**, tap **Sync workouts**. Grom checks the latest 10 Garmin activities by default. Change the limit to any value from 1 to 200 in the Garmin settings. The button runs all enabled sources and reports each result separately.

Grom stops checking at the first activity already imported from Garmin. It saves the selected activities from oldest to newest, so you can retry an interrupted import while those activities are still in the configured window. To pause sync, turn off the switch. **Disconnect** removes the saved key from Grom. If the key expires or is revoked, create a new key and connect again.

## What gets imported

Grom imports activities Garmin explicitly marks public. It skips multisport parent entries. Individual activities in the Garmin list can be imported if they are public. Grom prefers the original FIT, accepts an unambiguous GPX, and uses the activity summary if Garmin has no supported track. If a download or track fails, Grom reports the error so you can retry.

Original tracks can contain precise locations. Imported workouts appear under Grom’s normal sharing rules, including federation when enabled on your server. Changes to visibility or activity details in Garmin do not update a workout that was already imported into Grom.
