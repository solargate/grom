import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

const garminMaxTrackBytes = 20 << 20;
const garminDefaultSyncLimit = 10;
const garminMaxSyncLimit = 200;

int garminSyncLimit(int? value) =>
    (value ?? garminDefaultSyncLimit).clamp(1, garminMaxSyncLimit);

typedef GarminTrack = ({String filename, Uint8List bytes});

enum GarminProblem { authorization, rateLimit, request, track, storage, grom }

class GarminException implements Exception {
  const GarminException(this.problem, {this.statusCode});

  final GarminProblem problem;
  final int? statusCode;
}

/// HTTP transport for the official Garmin Connect Personal API.
class GarminApiClient {
  GarminApiClient({required http.Client client, DateTime Function()? clock})
      : _client = client,
        _clock = clock ?? DateTime.now;

  final http.Client _client;
  final DateTime Function() _clock;

  GarminApiSession session(String personalKey) =>
      GarminApiSession._(this, personalKey);

  Future<Uint8List> _request(
    String method,
    String path, {
    required String authorization,
    String accept = '*/*',
    Map<String, String>? query,
    int maxBytes = 4 << 20,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      Uri.https('personal.connectapi.garmin.com', path, query),
      abortTrigger: abort.future,
    )
      ..followRedirects = false
      ..headers.addAll({'Authorization': authorization, 'Accept': accept});

    Future<Uint8List> read() async {
      final response = await _client.send(request);
      final status = response.statusCode;
      if (status != 200) {
        await response.stream.listen(null).cancel();
        throw GarminException(
          status == 429 ? GarminProblem.rateLimit : GarminProblem.request,
          statusCode: status,
        );
      }
      final bytes = BytesBuilder(copy: false);
      if ((response.contentLength ?? 0) > maxBytes) {
        await response.stream.listen(null).cancel();
        throw const FormatException('Garmin response exceeds the size limit');
      }
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('Garmin response exceeds the size limit');
        }
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    }

    return read().timeout(timeout, onTimeout: () {
      abort.complete();
      throw const GarminException(GarminProblem.request);
    });
  }
}

class GarminApiSession {
  GarminApiSession._(this._client, this._personalKey);

  final GarminApiClient _client;
  final String _personalKey;
  String? _token;
  DateTime? _expiresAt;

  Future<void> authorize() async {
    if (_expiresAt?.isAfter(
          _client._clock().add(const Duration(minutes: 1)),
        ) ??
        false) {
      return;
    }
    const tokenPath =
        '/personalapitoken-service/personal-api/personal-api-key/token';
    final Uint8List bytes;
    try {
      bytes = await _client._request(
        'POST',
        tokenPath,
        authorization: 'ApiKey $_personalKey',
        maxBytes: 16 << 10,
      );
    } on GarminException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        throw const GarminException(GarminProblem.authorization);
      }
      rethrow;
    }

    final token = utf8.decode(bytes).trim();
    final parts = token.split('.');
    if (parts.length != 3 || parts.any((part) => part.isEmpty)) {
      throw const FormatException('Invalid Garmin token');
    }
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    final exp = payload is Map ? payload['exp'] : null;
    if (exp is! num || !exp.isFinite) {
      throw const FormatException('Garmin token has no expiration');
    }
    // This claim schedules renewal. Garmin validates the token on each request.
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
      (exp * 1000).round(),
      isUtc: true,
    );
    if (!expiresAt.isAfter(_client._clock())) {
      throw const GarminException(GarminProblem.authorization);
    }
    _token = token;
    _expiresAt = expiresAt;
  }

  Future<Uint8List> _get(
    String path, {
    Map<String, String>? query,
    String accept = 'application/json',
    bool isDownload = false,
  }) async {
    await authorize();
    Future<Uint8List> send(String accept) => _client._request(
          'GET',
          path,
          authorization: 'Bearer $_token',
          query: query,
          accept: accept,
          maxBytes: isDownload ? garminMaxTrackBytes + (1 << 20) : 4 << 20,
          timeout: isDownload
              ? const Duration(minutes: 2)
              : const Duration(seconds: 30),
        );

    Future<Uint8List> sendWithAcceptFallback() async {
      try {
        return await send(accept);
      } on GarminException catch (error) {
        if (error.statusCode != 406) rethrow;
        return send('*/*');
      }
    }

    try {
      return await sendWithAcceptFallback();
    } on GarminException catch (error) {
      if (error.statusCode == 403) {
        throw const GarminException(GarminProblem.authorization);
      }
      if (error.statusCode != 401) rethrow;
      _token = null;
      _expiresAt = null;
      await authorize();
      try {
        return await sendWithAcceptFallback();
      } on GarminException catch (retryError) {
        if (retryError.statusCode == 401 || retryError.statusCode == 403) {
          throw const GarminException(GarminProblem.authorization);
        }
        rethrow;
      }
    }
  }

  Future<List<Map<String, dynamic>>> listActivities({
    required int start,
    required int limit,
  }) async {
    final bytes = await _get(
      '/activitylist-service/activities/search/activities',
      query: {'start': '$start', 'limit': '$limit'},
    );
    final json = jsonDecode(utf8.decode(bytes));
    final entries =
        json is Map ? json['activities'] ?? json['activityList'] : json;
    if (entries is! List ||
        entries.any((entry) => entry is! Map<String, dynamic>)) {
      throw const FormatException('Invalid Garmin activity list');
    }
    return entries.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getActivity(String id) async {
    final bytes = await _get('/activity-service/activity/$id');
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Invalid Garmin activity');
    }
    return json;
  }

  Future<Uint8List?> downloadActivity(String id, {required bool manual}) async {
    try {
      return await _get(
        '/download-service/files/activity/$id',
        accept:
            'application/zip, application/x-zip-compressed, application/octet-stream',
        isDownload: true,
      );
    } on GarminException catch (error) {
      if (manual && error.statusCode == 404) return null;
      rethrow;
    } on FormatException {
      throw const GarminException(GarminProblem.track);
    }
  }
}
