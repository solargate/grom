import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../api_request.dart';
import '../auth_storage.dart';
import '../models/sport_types.dart';
import '../platform/garmin_track_stub.dart'
    if (dart.library.io) '../platform/garmin_track_io.dart';
import '../server_storage.dart';
import '../session.dart';
import 'garmin_activity.dart';
import 'garmin_api_client.dart';
import 'garmin_settings.dart';

class GarminSyncResult {
  const GarminSyncResult({
    this.created = 0,
    this.skipped = 0,
    this.summaries = 0,
    this.problem,
    this.cancelled = false,
  });

  final int created;
  final int skipped;
  final int summaries;
  final GarminProblem? problem;
  final bool cancelled;
}

class GarminSyncService extends ChangeNotifier {
  GarminSyncService({
    GarminApiClient? garmin,
    GarminSettingsStore? store,
    ApiRequest? grom,
    Future<String?> Function()? gromToken,
    String? Function()? server,
  })  : _garmin = garmin,
        _store = store ?? GarminSettingsStore(),
        _grom = grom ?? ApiRequest(),
        _gromToken = gromToken ?? AuthStorage.getToken,
        _server = server ?? (() => ServerStorage.cachedBaseUrl);

  final GarminSettingsStore _store;
  final ApiRequest _grom;
  final Future<String?> Function() _gromToken;
  final String? Function() _server;
  http.Client? _ownedHttpClient;
  GarminApiClient? _garmin;

  GarminAccount? _account;
  int _accountGeneration = 0;
  GarminSettings _settings = defaultGarminSettings;
  GarminApiSession? _session;
  bool _loading = false;
  bool _busy = false;
  GarminProblem? _loadProblem;
  bool _disposed = false;

  bool get loading => _loading;
  bool get busy => _busy || _loading;
  bool get enabled => _settings.enabled;
  int get limit => _settings.limit;
  bool get connected => _session != null;
  GarminAccount? get account => _account;
  String? get savedPersonalKey => _settings.personalKey;
  GarminProblem? get loadProblem => _loadProblem;

  GarminApiSession _newSession(String key) {
    final api =
        _garmin ??= GarminApiClient(client: _ownedHttpClient ??= http.Client());
    return api.session(key);
  }

  Future<void> useAccount(GarminAccount? account) async {
    if (_account == account || _disposed) return;
    _account = account;
    _accountGeneration++;
    _settings = defaultGarminSettings;
    _session = null;
    _loadProblem = null;
    _loading = account != null;
    _notify();
    if (account != null) await _load(account);
  }

  Future<void> retryLoad() async {
    final account = _account;
    if (account == null || busy || _loadProblem == null) return;
    _loading = true;
    _notify();
    await _load(account);
  }

  Future<void> _load(GarminAccount account) async {
    final generation = _accountGeneration;
    try {
      final settings = await _store.read(account);
      if (!_isCurrent(generation)) return;
      _settings = settings;
      final key = settings.personalKey;
      _session = key == null ? null : _newSession(key);
      _loadProblem = null;
    } on GarminException catch (error) {
      if (_isCurrent(generation)) _loadProblem = error.problem;
    } finally {
      if (_isCurrent(generation)) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<GarminProblem?> setEnabled(bool value) => _changeSettings(() async => (
        enabled: value,
        limit: limit,
        personalKey: _settings.personalKey,
      ));

  Future<GarminProblem?> setLimit(int value) => _changeSettings(() async => (
        enabled: enabled,
        limit: garminSyncLimit(value),
        personalKey: _settings.personalKey,
      ));

  Future<GarminProblem?> disconnect() => _changeSettings(
      () async => (enabled: enabled, limit: limit, personalKey: null));

  Future<GarminProblem?> connect(String key, int syncLimit) {
    final trimmed = key.trim();
    if (trimmed.isEmpty || RegExp(r'\s').hasMatch(trimmed)) {
      return Future.value(GarminProblem.authorization);
    }
    final session = _newSession(trimmed);
    return _changeSettings(() async {
      await session.authorize();
      return (
        enabled: true,
        limit: garminSyncLimit(syncLimit),
        personalKey: trimmed,
      );
    }, newSession: session);
  }

  Future<GarminProblem?> _changeSettings(
    Future<GarminSettings> Function() change, {
    GarminApiSession? newSession,
  }) async {
    final account = _account;
    final generation = _accountGeneration;
    if (account == null || busy || _loadProblem != null) {
      return GarminProblem.storage;
    }
    _busy = true;
    _notify();
    try {
      final settings = await change();
      if (!_isCurrent(generation)) return null;
      await _store.write(account, settings);
      if (!_isCurrent(generation)) return null;
      _settings = settings;
      _session = settings.personalKey == null ? null : newSession ?? _session;
      return null;
    } on GarminException catch (error) {
      return error.problem;
    } catch (_) {
      return GarminProblem.request;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<GarminSyncResult> syncWorkouts() async {
    final account = _account;
    final garmin = _session;
    final generation = _accountGeneration;
    if (account == null || garmin == null || !enabled || busy) {
      return const GarminSyncResult(cancelled: true);
    }
    final syncLimit = limit;
    _busy = true;
    _notify();

    var created = 0;
    var skipped = 0;
    var summaries = 0;
    GarminProblem? problem;
    var cancelled = false;
    String? token;
    try {
      token = await _gromToken();
      if (token == null || token.isEmpty) throw const _SessionChanged();
      await _checkSession(generation, account, token);

      final pending = <String, Map<String, dynamic>>{};
      for (var start = 0; start < syncLimit;) {
        final pageSize = math.min(50, syncLimit - start);
        final activities =
            await garmin.listActivities(start: start, limit: pageSize);
        var reachedDuplicate = false;
        for (final entry in activities.take(pageSize)) {
          final id = GarminActivity.activityId(entry);
          if (pending.containsKey(id)) continue;
          await _checkSession(generation, account, token);
          if (await _exists(token, id)) {
            reachedDuplicate = true;
            skipped++;
            break;
          }
          pending[id] = entry;
        }
        if (reachedDuplicate || activities.length < pageSize) break;
        start += pageSize;
        await _checkSession(generation, account, token);
      }

      // An earlier successful write must never hide an older failed import
      // behind the duplicate boundary on the next sync.
      for (final entry in pending.entries.toList().reversed) {
        await _checkSession(generation, account, token);
        final details = await garmin.getActivity(entry.key);
        final activity = GarminActivity(
            id: entry.key, details: details, listEntry: entry.value);
        if (!activity.isPublic || activity.isMultiSportParent) {
          skipped++;
          continue;
        }

        await _checkSession(generation, account, token);
        final archive = await garmin.downloadActivity(activity.id,
            manual: activity.isManual);
        final track = archive == null
            ? null
            : await readGarminTrack(activity.id, archive);
        var sport = activity.sportType;
        var start = activity.startDate;
        if (track != null && (sport == null || start == null)) {
          await _checkSession(generation, account, token);
          final parsed = await _grom.parseTrack(
            token: token,
            trackBytes: track.bytes,
            trackFilename: track.filename,
            notifyOnUnauthorized: false,
          );
          final parsedSport = parsed.sportType;
          if (sport == null &&
              parsedSport != null &&
              sportTypeById(parsedSport) != null) {
            sport = parsedSport;
          }
          start ??= parsed.startDate;
        }
        if (start == null) {
          throw const FormatException('Missing Garmin start date');
        }

        await _checkSession(generation, account, token);
        try {
          await _grom.createWorkoutMultipart(
            token: token,
            fields: activity.createFields(
              sport: sport ?? 'Workout',
              start: start,
              hasTrack: track != null,
            ),
            trackBytes: track?.bytes,
            trackFilename: track?.filename,
            notifyOnUnauthorized: false,
          );
          created++;
          if (track == null) summaries++;
        } on ApiException catch (error) {
          if (error.statusCode != 409) rethrow;
          await _checkSession(generation, account, token);
          if (!await _exists(token, activity.id)) rethrow;
          skipped++;
        }
      }
    } on _SessionChanged {
      cancelled = true;
    } on GarminException catch (error) {
      problem = error.problem;
      if (problem == GarminProblem.authorization && _isCurrent(generation)) {
        _session = null;
        _settings = (enabled: enabled, limit: limit, personalKey: null);
        try {
          await _store.write(account, _settings);
        } on GarminException catch (storageError) {
          problem = storageError.problem;
        }
      }
    } on ApiException catch (error) {
      problem = GarminProblem.grom;
      if (error.statusCode == 401 && token != null) {
        try {
          await _checkSession(generation, account, token);
          await SessionCoordinator.instance.notifyUnauthorized();
        } on _SessionChanged {
          // A response for the old account must not clear the new session.
        }
        cancelled = true;
      }
    } catch (_) {
      problem = GarminProblem.request;
    } finally {
      _busy = false;
      _notify();
    }

    return GarminSyncResult(
      created: created,
      skipped: skipped,
      summaries: summaries,
      problem: problem,
      cancelled: cancelled || !_isCurrent(generation),
    );
  }

  Future<bool> _exists(String token, String id) => _grom.hasExternalID(
        token: token,
        name: garminExternalIdName,
        id: id,
        notifyOnUnauthorized: false,
      );

  bool _isCurrent(int generation) =>
      !_disposed && _accountGeneration == generation;

  Future<void> _checkSession(
    int generation,
    GarminAccount account,
    String expectedToken,
  ) async {
    final token = await _gromToken();
    if (!_isCurrent(generation) ||
        _server() != account.server ||
        token != expectedToken) {
      throw const _SessionChanged();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session = null;
    _settings = defaultGarminSettings;
    _ownedHttpClient?.close();
    super.dispose();
  }
}

class _SessionChanged implements Exception {
  const _SessionChanged();
}
