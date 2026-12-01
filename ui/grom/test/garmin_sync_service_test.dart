import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/api_request.dart';
import 'package:grom/server_storage.dart';
import 'package:grom/services/garmin_api_client.dart';
import 'package:grom/services/garmin_settings.dart';
import 'package:grom/services/garmin_sync_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _account = (server: 'https://grom.test', userId: 'owner');
const _otherAccount = (server: 'https://grom.test', userId: 'other');

class _Harness {
  _Harness() {
    final garmin = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST') {
        expect(request.headers['Authorization'], 'ApiKey api-test-key');
        final expires =
            DateTime.utc(2026, 12, 2).millisecondsSinceEpoch ~/ 1000;
        final payload =
            base64Url.encode(utf8.encode(jsonEncode({'exp': expires})));
        return http.Response('header.$payload.signature', 200);
      }
      expect(request.url.host, 'personal.connectapi.garmin.com');
      expect(request.headers['Authorization'], startsWith('Bearer header.'));
      if (rejectBearer) return http.Response('', 401);
      if (path.endsWith('search/activities')) {
        final start = int.parse(request.url.queryParameters['start']!);
        final limit = int.parse(request.url.queryParameters['limit']!);
        offsets.add(start);
        return http.Response(
            jsonEncode(
              ids
                  .skip(start)
                  .take(limit)
                  .map((id) => {'activityId': id})
                  .toList(),
            ),
            200);
      }
      final id = request.url.pathSegments.last;
      if (path.startsWith('/activity-service/')) {
        return http.Response(
            jsonEncode({
              'activityId': id,
              'activityName': 'Activity $id',
              if (privacy[id] != 'unknown')
                'accessControlRuleDTO': {'typeKey': privacy[id] ?? 'public'},
              'isMultiSportParent': parentId == id,
              'metadataDTO': {'manualActivity': !archives.containsKey(id)},
              'activityTypeDTO': {'typeKey': 'trail_running'},
              'summaryDTO': {
                'startTimeGMT': '2026-11-29 12:00:00',
                'distance': 600,
                'movingDuration': 120,
                'elapsedDuration': 150,
                'maxSpeed': 5,
              },
            }),
            200);
      }
      expect(path, '/download-service/files/activity/$id');
      downloads.add(id);
      await beforeDownload?.call(id);
      if (downloadErrorAt == id) return http.Response('', 429);
      final archive = archives[id];
      return archive == null
          ? http.Response('', 404)
          : http.Response.bytes(archive, 200);
    });

    final grom = MockClient.streaming((request, bodyStream) async {
      expect(request.url.host, 'grom.test');
      expect(request.headers['Authorization'], 'Bearer grom-jwt');
      await bodyStream.drain<void>();
      if (request.method == 'GET') {
        expect(request.url.path, '/api/v1/workouts/external');
        expect(request.url.queryParameters['name'], 'garmin');
        final id = request.url.queryParameters['id']!;
        checked.add(id);
        return _json({'exists': existing.contains(id)}, 200);
      }

      expect(request.url.path, '/api/v1/workouts');
      final multipart = request as http.MultipartRequest;
      final fields = multipart.fields;
      expect(fields['external_id_name'], 'garmin');
      final id = fields['external_id_id']!;
      createAttempts.add(id);
      if (unrelatedConflictAt == id) return _json({'error': 'conflict'}, 409);
      if (concurrentAt == id) {
        existing.add(id);
        return _json({'error': 'conflict'}, 409);
      }
      existing.add(id);
      submittedFields[id] = Map.of(fields);
      submittedTracks[id] =
          multipart.files.map((file) => file.filename!).toList();
      return _json({
        'id': id,
        'name': fields['name'],
        'start_date': fields['start_date'],
        'sport_type': fields['sport_type'],
        'duration_seconds': 120,
        'distance': 600,
      }, 201);
    });

    service = GarminSyncService(
      garmin: GarminApiClient(
          client: garmin, clock: () => DateTime.utc(2026, 12, 1)),
      store: store,
      grom: ApiRequest(client: grom),
      gromToken: () async => jwt,
    );
  }

  final store = GarminSettingsStore();
  late final GarminSyncService service;
  String? jwt = 'grom-jwt';
  bool rejectBearer = false;
  final ids = <String>[];
  final existing = <String>{};
  final offsets = <int>[];
  final checked = <String>[];
  final downloads = <String>[];
  final privacy = <String, String>{};
  final archives = <String, Uint8List>{};
  final createAttempts = <String>[];
  final submittedFields = <String, Map<String, String>>{};
  final submittedTracks = <String, List<String>>{};
  String? parentId;
  String? downloadErrorAt;
  String? concurrentAt;
  String? unrelatedConflictAt;
  Future<void> Function(String)? beforeDownload;

  Future<void> connect({int limit = 10}) async {
    await service.useAccount(_account);
    expect(await service.connect('api-test-key', limit), isNull);
  }
}

http.StreamedResponse _json(Map<String, dynamic> body, int status) =>
    http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(body))), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Harness harness;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ServerStorage.clear();
    await ServerStorage.saveBaseUrl(_account.server);
    harness = _Harness();
  });

  tearDown(() async {
    harness.service.dispose();
    await ServerStorage.clear();
  });

  test(
      'stops at the first stored ID and uploads only confirmed public activities',
      () async {
    final fit = File('../../testdata/tracks/1-ride.fit').readAsBytesSync();
    harness
      ..ids.addAll(['9', '8', '7', '6', '5', '4', '3', '2'])
      ..existing.add('3')
      ..privacy.addAll({'8': 'private', '7': 'unknown', '6': 'subscribers'})
      ..parentId = '5'
      ..archives['9'] = ZipEncoder().encodeBytes(
        Archive()..add(ArchiveFile.bytes('9_ACTIVITY.fit', fit)),
      );
    await harness.connect();

    final result = await harness.service.syncWorkouts();

    expect(result.problem, isNull);
    expect(result.created, 2);
    expect(result.summaries, 1);
    expect(result.skipped, 5);
    expect(harness.checked, ['9', '8', '7', '6', '5', '4', '3']);
    expect(harness.downloads, ['4', '9']);
    expect(harness.createAttempts, ['4', '9']);
    expect(harness.submittedTracks, {
      '4': <String>[],
      '9': ['garmin_9.fit'],
    });
    final fields = harness.submittedFields['9']!;
    expect(fields['sport_type'], 'TrailRun');
    expect(fields['start_date'], '2026-11-29T12:00:00.000Z');
    expect(fields['duration_seconds'], '120');
    expect(fields['duration_total_seconds'], '150');
    expect(fields['speed_max_kmh'], '18.0');
  });

  test(
      'checks the next Garmin page only when the dedup boundary is beyond the first page',
      () async {
    harness.ids.addAll(List.generate(53, (index) => '${100 - index}'));
    harness.existing.add('49');
    harness.privacy
        .addEntries(harness.ids.map((id) => MapEntry(id, 'private')));
    await harness.connect(limit: 53);

    final result = await harness.service.syncWorkouts();

    expect(result.problem, isNull);
    expect(result.created, 0);
    expect(result.skipped, 52);
    expect(harness.offsets, [0, 50]);
    expect(harness.checked.last, '49');
    expect(harness.downloads, isEmpty);
  });

  test('a retry resumes a partial batch without losing the failed activity',
      () async {
    harness
      ..ids.addAll(['9', '8', '7'])
      ..downloadErrorAt = '8';
    await harness.connect();

    final partial = await harness.service.syncWorkouts();
    expect(partial.created, 1);
    expect(partial.problem, GarminProblem.rateLimit);
    expect(harness.downloads, ['7', '8']);
    expect(harness.createAttempts, ['7']);

    harness.downloadErrorAt = null;
    final retry = await harness.service.syncWorkouts();
    expect(retry.created, 2);
    expect(retry.problem, isNull);
    expect(harness.createAttempts, ['7', '8', '9']);
    expect((await harness.service.syncWorkouts()).created, 0);
  });

  test('rechecks a 409 and skips only a confirmed concurrent create', () async {
    harness
      ..ids.addAll(['9', '8'])
      ..concurrentAt = '8'
      ..unrelatedConflictAt = '9';
    await harness.connect();

    final result = await harness.service.syncWorkouts();

    expect(result.skipped, 1);
    expect(result.created, 0);
    expect(result.problem, GarminProblem.grom);
    expect(harness.checked, ['9', '8', '8', '9']);
  });

  test('rejects concurrent sync and stops before upload after a session switch',
      () async {
    final downloadStarted = Completer<void>();
    final allowDownload = Completer<void>();
    harness
      ..ids.addAll(['9', '8'])
      ..beforeDownload = (_) async {
        downloadStarted.complete();
        await allowDownload.future;
      };
    await harness.connect();

    final active = harness.service.syncWorkouts();
    await downloadStarted.future;
    expect((await harness.service.syncWorkouts()).cancelled, isTrue);
    harness.jwt = 'new-jwt';
    await harness.service.useAccount(_otherAccount);
    allowDownload.complete();

    expect((await active).cancelled, isTrue);
    expect(harness.createAttempts, isEmpty);
    expect(harness.service.connected, isFalse);
  });

  test('keeps preferences per account and server and removes a rejected key',
      () async {
    await harness.connect(limit: 27);
    expect(await harness.service.setEnabled(false), isNull);
    await harness.service.useAccount(_otherAccount);
    expect(harness.service.enabled, isFalse);
    expect(harness.service.connected, isFalse);
    await harness.service
        .useAccount((server: 'https://other.test', userId: 'owner'));
    expect(harness.service.connected, isFalse);

    await harness.service.useAccount(_account);
    expect(harness.service.enabled, isFalse);
    expect(harness.service.connected, isTrue);
    expect(harness.service.limit, 27);
    await harness.service.setEnabled(true);
    harness.rejectBearer = true;

    final result = await harness.service.syncWorkouts();
    expect(result.problem, GarminProblem.authorization);
    expect(harness.service.connected, isFalse);
    expect((await harness.store.read(_account)).personalKey, isNull);
  });
}
