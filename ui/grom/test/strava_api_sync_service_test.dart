import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grom/api_request.dart';
import 'package:grom/auth_storage.dart';
import 'package:grom/server_storage.dart';
import 'package:grom/services/strava_api_auth.dart';
import 'package:grom/services/strava_api_client.dart';
import 'package:grom/services/strava_api_constants.dart';
import 'package:grom/services/strava_api_storage.dart';
import 'package:grom/services/strava_api_sync_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _workoutJson(String id) => {
      'id': id,
      'name': 'Workout',
      'sport_type': 'Run',
      'start_date': '2026-09-05T10:00:00Z',
      'duration_seconds': 100,
      'distance': 1000.0,
      'has_media': false,
      'media_files': <String>[],
    };

Map<String, dynamic> _activityJson(
  int id, {
  String name = 'Activity',
  String? deviceName,
  double? elevationGain,
  double? elevLow,
  double? elevHigh,
  double? maxSpeed,
  double? averageSpeed,
  double? averageHeartrate,
  double? maxHeartrate,
  double? averageCadence,
  double? averageWatts,
  double? maxWatts,
  double? calories,
}) =>
    {
      'id': id,
      'name': name,
      'sport_type': 'Run',
      'type': 'Run',
      'start_date': '2026-09-05T12:00:00Z',
      'moving_time': 600,
      'elapsed_time': 620,
      'distance': 2000,
      'total_photo_count': 0,
      if (deviceName != null) 'device_name': deviceName,
      if (elevationGain != null) 'total_elevation_gain': elevationGain,
      if (elevLow != null) 'elev_low': elevLow,
      if (elevHigh != null) 'elev_high': elevHigh,
      if (maxSpeed != null) 'max_speed': maxSpeed,
      if (averageSpeed != null) 'average_speed': averageSpeed,
      if (averageHeartrate != null) 'average_heartrate': averageHeartrate,
      if (maxHeartrate != null) 'max_heartrate': maxHeartrate,
      if (averageCadence != null) 'average_cadence': averageCadence,
      if (averageWatts != null) 'average_watts': averageWatts,
      if (maxWatts != null) 'max_watts': maxWatts,
      if (calories != null) 'calories': calories,
    };

Future<void> _seedConnectedPrefs({int? syncLimit}) async {
  SharedPreferences.setMockInitialValues({
    stravaApiEnabledStorageKey: true,
    stravaApiClientIdStorageKey: '1',
    stravaApiClientSecretStorageKey: 'secret',
    stravaApiConnectedStorageKey: true,
    stravaApiAccessTokenStorageKey: 'access',
    stravaApiRefreshTokenStorageKey: 'refresh',
    stravaApiExpiresAtStorageKey:
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
    if (syncLimit != null) stravaApiSyncLimitStorageKey: syncLimit,
  });
  await ServerStorage.clear();
  await ServerStorage.saveBaseUrl('https://grom.test');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    await ServerStorage.clear();
  });

  test('an expired Grom session during upload aborts the Strava batch',
      () async {
    await _seedConnectedPrefs();
    await AuthStorage.saveToken('grom-jwt');
    final lookedUp = <String>[];
    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: MockClient((request) async {
        if (request.method == 'GET') {
          lookedUp.add(request.url.queryParameters['id']!);
          return http.Response('{"exists":false}', 200);
        }
        return http.Response('{"error":"unauthorized"}', 401);
      })),
      auth: StravaApiAuth(httpClient: MockClient((_) async {
        fail('token refresh should not be needed');
      })),
      client: StravaApiClient(httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/athlete/activities')) {
          return http.Response(
              jsonEncode([_activityJson(2), _activityJson(1)]), 200);
        }
        return http.Response('[]', 404);
      })),
      tokenProvider: AuthStorage.getToken,
    );
    await service.loadFromStorage();

    final result = await service.syncWorkouts();

    expect(result.kind, StravaApiSyncResultKind.cancelled);
    expect(lookedUp, ['2']);
    expect(await AuthStorage.getToken(), isNull);
  });

  test('sync stops at first already-imported activity', () async {
    await _seedConnectedPrefs();
    final existingIds = <String>{'102'};
    var createCount = 0;

    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        final id = request.url.queryParameters['id'] ?? '';
        return http.Response(
          jsonEncode({'exists': existingIds.contains(id)}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        createCount++;
        return http.Response(
          jsonEncode(_workoutJson('w$createCount')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected grom request ${request.method} ${request.url}');
    });

    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(103, name: 'Newest'),
            _activityJson(102, name: 'Already imported'),
            _activityJson(101, name: 'Older should not run'),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('[]', 404);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        final id = int.parse(request.url.pathSegments.last);
        return http.Response(
          jsonEncode(_activityJson(id)),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected strava request ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async {
          fail('token refresh should not be needed');
        }),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();

    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(result.importedCount, 1);
    expect(createCount, 1);
  });

  test('sync returns noNewWorkouts when newest already exists', () async {
    await _seedConnectedPrefs();
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected grom request ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([_activityJson(1)]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected strava request ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.noNewWorkouts);
  });

  test('sync uses stored sync limit as per_page', () async {
    await _seedConnectedPrefs(syncLimit: 7);
    http.Request? listRequest;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        listRequest = request;
        return http.Response(
          jsonEncode([_activityJson(1)]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    expect(service.syncLimit, 7);
    await service.syncWorkouts();
    expect(listRequest!.url.queryParameters['per_page'], '7');
  });

  test('sync returns notEnabled and notConnected', () async {
    SharedPreferences.setMockInitialValues({
      stravaApiEnabledStorageKey: false,
      stravaApiConnectedStorageKey: false,
    });
    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(
        client: MockClient((_) async => fail('no network')),
      ),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no network')),
      ),
      client: StravaApiClient(
        httpClient: MockClient((_) async => fail('no network')),
      ),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    expect(
      (await service.syncWorkouts()).kind,
      StravaApiSyncResultKind.notEnabled,
    );

    await service.setEnabled(true);
    expect(
      (await service.syncWorkouts()).kind,
      StravaApiSyncResultKind.notConnected,
    );
  });

  test('sync maps Strava 401 to authFailed', () async {
    await _seedConnectedPrefs();
    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(
        client: MockClient((_) async => fail('grom unused')),
      ),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({'message': 'Authorization Error'}),
            401,
          ),
        ),
      ),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.authFailed);
    expect(result.message, 'Authorization Error');
  });

  test('sync sends Strava activity metrics including elevation', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'distance': body.contains('name="distance"') && body.contains('2000')
              ? 'yes'
              : 'no',
          'duration':
              body.contains('name="duration_seconds"') && body.contains('600')
                  ? 'yes'
                  : 'no',
          'duration_total': body.contains('name="duration_total_seconds"') &&
                  body.contains('620')
              ? 'yes'
              : 'no',
          'elevation_gain':
              body.contains('name="elevation_gain"') && body.contains('516')
                  ? 'yes'
                  : 'no',
          'elevation_low':
              body.contains('name="elevation_low"') && body.contains('10')
                  ? 'yes'
                  : 'no',
          'elevation_high':
              body.contains('name="elevation_high"') && body.contains('200')
                  ? 'yes'
                  : 'no',
          'speed_max': body.contains('name="speed_max_kmh"') ? 'yes' : 'no',
          'speed_avg': body.contains('name="speed_avg_kmh"') ? 'yes' : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(
              42,
              elevationGain: 516,
              elevLow: 10,
              elevHigh: 200,
              maxSpeed: 10,
              averageSpeed: 5,
            ),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('[]', 404);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(
            _activityJson(
              42,
              elevationGain: 516,
              elevLow: 10,
              elevHigh: 200,
              maxSpeed: 10,
              averageSpeed: 5,
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(createFields!['distance'], 'yes');
    expect(createFields!['duration'], 'yes');
    expect(createFields!['duration_total'], 'yes');
    expect(createFields!['elevation_gain'], 'yes');
    expect(createFields!['elevation_low'], 'yes');
    expect(createFields!['elevation_high'], 'yes');
    expect(createFields!['speed_max'], 'yes');
    expect(createFields!['speed_avg'], 'yes');
  });

  test('sync with FIT track still sends Strava activity metrics', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('name="track"') ||
                  body.contains('filename="strava_77.fit"')
              ? 'yes'
              : 'no',
          'distance': body.contains('name="distance"') && body.contains('2000')
              ? 'yes'
              : 'no',
          'elevation_gain':
              body.contains('name="elevation_gain"') && body.contains('516')
                  ? 'yes'
                  : 'no',
          'elevation_low':
              body.contains('name="elevation_low"') && body.contains('10')
                  ? 'yes'
                  : 'no',
          'elevation_high':
              body.contains('name="elevation_high"') && body.contains('200')
                  ? 'yes'
                  : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final activity = _activityJson(
      77,
      name: 'Outdoor',
      elevationGain: 516,
      elevLow: 10,
      elevHigh: 200,
    );
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([activity]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response(
          jsonEncode({
            'latlng': {
              'data': [
                [55.75, 37.61],
                [55.76, 37.62],
              ],
            },
            'time': {
              'data': [0, 60],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(activity),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(createFields!['has_track'], 'yes');
    expect(createFields!['distance'], 'yes');
    expect(createFields!['elevation_gain'], 'yes');
    expect(createFields!['elevation_low'], 'yes');
    expect(createFields!['elevation_high'], 'yes');
  });

  test('sync sends elevation_gain 0 and omits missing elev low/high', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        final elevGainMatch = RegExp(
          r'name="elevation_gain"[\s\S]*?\r?\n\r?\n([^\r\n]+)',
        ).firstMatch(body);
        createFields = {
          'elevation_gain_value': elevGainMatch?.group(1) ?? '',
          'elevation_low': body.contains('name="elevation_low"') ? 'yes' : 'no',
          'elevation_high':
              body.contains('name="elevation_high"') ? 'yes' : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final activity = _activityJson(88, elevationGain: 0);
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([activity]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('[]', 404);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(activity),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(
      double.tryParse(createFields!['elevation_gain_value'] ?? ''),
      0,
    );
    expect(createFields!['elevation_low'], 'no');
    expect(createFields!['elevation_high'], 'no');
  });

  test('sync imports without track when streams unavailable', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        // Multipart: inspect body for external id field markers.
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track':
              body.contains('filename="track"') || body.contains('name="track"')
                  ? 'yes'
                  : 'no',
          'external': body.contains('strava') ? 'yes' : 'no',
          'device': body.contains('Garmin Edge 530') ? 'yes' : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(55, name: 'Indoor', deviceName: 'Garmin Edge 530'),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('[]', 404);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(
            _activityJson(55, name: 'Indoor', deviceName: 'Garmin Edge 530'),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(result.importedCount, 1);
    expect(createFields!['has_track'], 'no');
    expect(createFields!['external'], 'yes');
    expect(createFields!['device'], 'yes');
  });

  test('sync attaches FIT track with heart rate from streams', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('name="track"') ||
                  body.contains('filename="strava_55.fit"')
              ? 'yes'
              : 'no',
          'filename': body.contains('strava_55.fit') ? 'yes' : 'no',
          'fit_magic': body.contains('.FIT') ? 'yes' : 'no',
          'device': body.contains('Garmin Edge 530') ? 'yes' : 'no',
          'hr_fields': body.contains('heart_rate_avg') &&
                  body.contains('140') &&
                  body.contains('heart_rate_max') &&
                  body.contains('145')
              ? 'yes'
              : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(
              55,
              name: 'HR Run',
              deviceName: 'Garmin Edge 530',
              averageHeartrate: 140,
              maxHeartrate: 145,
            ),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        expect(
          request.url.queryParameters['keys'],
          'time,latlng,distance,altitude,velocity_smooth,heartrate,cadence,watts,temp,moving,grade_smooth',
        );
        return http.Response(
          jsonEncode({
            'latlng': {
              'data': [
                [55.75, 37.61],
                [55.76, 37.62],
              ],
            },
            'time': {
              'data': [0, 60],
            },
            'altitude': {
              'data': [100.0, 102.0],
            },
            'heartrate': {
              'data': [120, 145],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(_activityJson(
            55,
            name: 'HR Run',
            deviceName: 'Garmin Edge 530',
            averageHeartrate: 140,
            maxHeartrate: 145,
          )),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(result.importedCount, 1);
    expect(createFields!['has_track'], 'yes');
    expect(createFields!['filename'], 'yes');
    expect(createFields!['fit_magic'], 'yes');
    expect(createFields!['device'], 'yes');
    expect(createFields!['hr_fields'], 'yes');
  });

  test('sync attaches FIT without GPS when only HR streams exist', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('filename="strava_77.fit"') ? 'yes' : 'no',
          'fit_magic': body.contains('.FIT') ? 'yes' : 'no',
          'hr_avg': body.contains('heart_rate_avg') && body.contains('128')
              ? 'yes'
              : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(
              77,
              name: 'Strength',
              averageHeartrate: 128,
              maxHeartrate: 150,
            ),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response(
          jsonEncode({
            'time': {
              'data': [0, 30, 60],
            },
            'heartrate': {
              'data': [110, 128, 150],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(_activityJson(
            77,
            name: 'Strength',
            averageHeartrate: 128,
            maxHeartrate: 150,
          )),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(createFields!['has_track'], 'yes');
    expect(createFields!['fit_magic'], 'yes');
    expect(createFields!['hr_avg'], 'yes');
  });

  test('sync sends HR summary fields when streams unavailable', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('filename="') ? 'yes' : 'no',
          'hr_avg': body.contains('heart_rate_avg') && body.contains('122')
              ? 'yes'
              : 'no',
          'calories':
              body.contains('calories') && body.contains('300') ? 'yes' : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(
              88,
              name: 'No streams',
              averageHeartrate: 122,
              maxHeartrate: 160,
              calories: 300,
            ),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('[]', 404);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(_activityJson(
            88,
            name: 'No streams',
            averageHeartrate: 122,
            maxHeartrate: 160,
            calories: 300,
          )),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(createFields!['has_track'], 'no');
    expect(createFields!['hr_avg'], 'yes');
    expect(createFields!['calories'], 'yes');
  });

  test('sync imports without track when streams fetch fails', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('filename="') ? 'yes' : 'no',
          'external': body.contains('external_id_id') && body.contains('91')
              ? 'yes'
              : 'no',
          'hr_avg': body.contains('heart_rate_avg') && body.contains('130')
              ? 'yes'
              : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([
            _activityJson(91, name: 'Streams fail', averageHeartrate: 130),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response('server error', 500);
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(
            _activityJson(91, name: 'Streams fail', averageHeartrate: 130),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(result.importedCount, 1);
    expect(createFields!['has_track'], 'no');
    expect(createFields!['external'], 'yes');
    expect(createFields!['hr_avg'], 'yes');
  });

  test('sync sends cadence_max from stream samples', () async {
    await _seedConnectedPrefs();
    Map<String, String>? createFields;
    final gromClient = MockClient((request) async {
      if (request.url.path.endsWith('/workouts/external')) {
        return http.Response(
          jsonEncode({'exists': false}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/workouts')) {
        final body = latin1.decode(request.bodyBytes, allowInvalid: true);
        createFields = {
          'has_track': body.contains('filename="strava_66.fit"') ? 'yes' : 'no',
          'cadence_avg': body.contains('cadence_avg') && body.contains('88')
              ? 'yes'
              : 'no',
          'cadence_max': body.contains('cadence_max') && body.contains('96')
              ? 'yes'
              : 'no',
        };
        return http.Response(
          jsonEncode(_workoutJson('w1')),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });
    final activity = _activityJson(
      66,
      name: 'Cadence ride',
      averageCadence: 88,
    );
    final stravaClient = MockClient((request) async {
      if (request.url.path.endsWith('/athlete/activities')) {
        return http.Response(
          jsonEncode([activity]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/streams')) {
        return http.Response(
          jsonEncode({
            'time': {
              'data': [0, 30, 60],
            },
            'cadence': {
              'data': [80, 96, 90],
            },
            'heartrate': {
              'data': [110, 120, 115],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (RegExp(r'/activities/\d+$').hasMatch(request.url.path)) {
        return http.Response(
          jsonEncode(activity),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      fail('unexpected ${request.url}');
    });

    final service = StravaApiSyncService.forTesting(
      api: ApiRequest(client: gromClient),
      auth: StravaApiAuth(
        httpClient: MockClient((_) async => fail('no refresh')),
      ),
      client: StravaApiClient(httpClient: stravaClient),
      tokenProvider: () async => 'grom-jwt',
    );
    await service.loadFromStorage();
    final result = await service.syncWorkouts();
    expect(result.kind, StravaApiSyncResultKind.imported);
    expect(createFields!['has_track'], 'yes');
    expect(createFields!['cadence_avg'], 'yes');
    expect(createFields!['cadence_max'], 'yes');
  });

  test('stravaApiSyncResultSnackBarMessage maps kinds', () {
    expect(
      stravaApiSyncResultSnackBarMessage(
        const StravaApiSyncResult(
          kind: StravaApiSyncResultKind.imported,
          importedCount: 3,
        ),
        imported: (c) => 'imported $c',
        noNewWorkouts: 'none',
        notConnected: 'nc',
        notEnabled: 'ne',
        authFailed: 'af',
        cancelled: 'ca',
        syncError: (m) => 'err $m',
      ),
      'imported 3',
    );
    expect(
      stravaApiSyncResultSnackBarMessage(
        const StravaApiSyncResult(
          kind: StravaApiSyncResultKind.error,
          message: 'boom',
        ),
        imported: (_) => '',
        noNewWorkouts: 'none',
        notConnected: 'nc',
        notEnabled: 'ne',
        authFailed: 'af',
        cancelled: 'ca',
        syncError: (m) => 'err $m',
      ),
      'err boom',
    );
    expect(
      stravaApiSyncResultSnackBarMessage(
        const StravaApiSyncResult(kind: StravaApiSyncResultKind.notEnabled),
        imported: (_) => '',
        noNewWorkouts: 'none',
        notConnected: 'nc',
        notEnabled: 'ne',
        authFailed: 'af',
        cancelled: 'ca',
        syncError: (m) => 'err $m',
      ),
      'ne',
    );
  });

  test('clampStravaApiSyncLimit bounds and default', () {
    expect(clampStravaApiSyncLimit(null), kStravaApiSyncLimitDefault);
    expect(clampStravaApiSyncLimit(0), kStravaApiSyncLimitDefault);
    expect(clampStravaApiSyncLimit(1), 1);
    expect(clampStravaApiSyncLimit(10), 10);
    expect(clampStravaApiSyncLimit(200), 200);
    expect(clampStravaApiSyncLimit(201), kStravaApiSyncLimitMax);
  });
}
