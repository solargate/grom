import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grom/services/garmin_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _token(DateTime expiration, String signature) {
  final payload =
      jsonEncode({'exp': expiration.millisecondsSinceEpoch ~/ 1000});
  return 'header.${base64Url.encode(utf8.encode(payload))}.$signature';
}

void main() {
  test('exchanges the key directly and retries a Garmin 401 once', () async {
    final clock = DateTime.utc(2026, 12, 1);
    var exchanges = 0;
    var requests = 0;
    final client = GarminApiClient(
      clock: () => clock,
      client: MockClient((request) async {
        expect(request.url.host, 'personal.connectapi.garmin.com');
        expect(request.followRedirects, isFalse);
        if (request.method == 'POST') {
          expect(request.url.path,
              '/personalapitoken-service/personal-api/personal-api-key/token');
          expect(request.headers['Authorization'], 'ApiKey test-key');
          exchanges++;
          return http.Response(
            _token(clock.add(const Duration(hours: 24)), 'token-$exchanges'),
            200,
          );
        }
        expect(request.url.queryParameters, {'start': '50', 'limit': '10'});
        expect(request.headers['Authorization'], endsWith('token-$exchanges'));
        requests++;
        return requests == 1
            ? http.Response('revoked token', 401)
            : http.Response('[{"activityId": 123}]', 200);
      }),
    );
    final session = client.session('test-key');
    await session.authorize();

    final records = await session.listActivities(start: 50, limit: 10);
    expect(records.single['activityId'], 123);
    expect(exchanges, 2);
    expect(requests, 2);
  });

  test('renews an expired token without sending it to the activities API',
      () async {
    var clock = DateTime.utc(2026, 12, 1);
    var exchanges = 0;
    final client = GarminApiClient(
      clock: () => clock,
      client: MockClient((request) async {
        if (request.method == 'POST') {
          exchanges++;
          return http.Response(
            _token(clock.add(const Duration(hours: 1)), 'token-$exchanges'),
            200,
          );
        }
        expect(request.headers['Authorization'], endsWith('token-2'));
        return http.Response('[]', 200);
      }),
    );
    final session = client.session('test-key');
    await session.authorize();
    clock = clock.add(const Duration(hours: 2));

    expect(await session.listActivities(start: 0, limit: 10), isEmpty);
    expect(exchanges, 2);
  });

  test('treats a second 401 as a rejected connection', () async {
    final clock = DateTime.utc(2026, 12, 1);
    var exchanges = 0;
    final client = GarminApiClient(
      clock: () => clock,
      client: MockClient((request) async {
        if (request.method == 'POST') {
          exchanges++;
          return http.Response(
            _token(clock.add(const Duration(hours: 1)), 'token-$exchanges'),
            200,
          );
        }
        return http.Response('', 401);
      }),
    );

    await expectLater(
      client.session('test-key').listActivities(start: 0, limit: 10),
      throwsA(isA<GarminException>().having(
        (error) => error.problem,
        'problem',
        GarminProblem.authorization,
      )),
    );
    expect(exchanges, 2);
  });
}
