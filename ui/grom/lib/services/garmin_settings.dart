import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'garmin_api_client.dart';

typedef GarminAccount = ({String server, String userId});
typedef GarminSettings = ({bool enabled, int limit, String? personalKey});

const GarminSettings defaultGarminSettings = (
  enabled: false,
  limit: garminDefaultSyncLimit,
  personalKey: null,
);

class GarminSettingsStore {
  String _key(GarminAccount account) =>
      'garmin_settings:${jsonEncode([account.server, account.userId])}';

  Future<GarminSettings> read(GarminAccount account) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(account));
      if (raw == null) return defaultGarminSettings;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return (
        enabled: data['enabled'] == true,
        limit: garminSyncLimit(data['limit'] as int?),
        personalKey: data['personalKey'] as String?,
      );
    } catch (_) {
      throw const GarminException(GarminProblem.storage);
    }
  }

  Future<void> write(GarminAccount account, GarminSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(
        _key(account),
        jsonEncode({
          'enabled': settings.enabled,
          'limit': settings.limit,
          if (settings.personalKey != null) 'personalKey': settings.personalKey,
        }),
      );
      if (!saved) throw const GarminException(GarminProblem.storage);
    } catch (_) {
      throw const GarminException(GarminProblem.storage);
    }
  }
}
