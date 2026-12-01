import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/pages/external_integrations_tab.dart';
import 'package:grom/services/garmin_api_client.dart';
import 'package:grom/services/garmin_sync_service.dart';
import 'package:grom/widgets/garmin_settings_section.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Garmin settings appear between track import and Strava on Android',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = GarminSyncService(
      garmin: GarminApiClient(
        clock: () => DateTime.utc(2026, 12, 1),
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'ApiKey test-key');
          final expires =
              DateTime.utc(2026, 12, 2).millisecondsSinceEpoch ~/ 1000;
          final payload =
              base64Url.encode(utf8.encode(jsonEncode({'exp': expires})));
          return http.Response('header.$payload.signature', 200);
        }),
      ),
    );
    addTearDown(service.dispose);
    final l10n = lookupAppLocalizations(const Locale('en'));
    await service.useAccount((server: 'https://grom.test', userId: 'owner'));
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ExternalIntegrationsTab(garmin: service)),
    ));
    await tester.pumpAndSettle();
    if (kIsWeb) {
      expect(find.byType(GarminSettingsSection), findsNothing);
      return;
    }

    final section = find.byType(GarminSettingsSection);
    expect(section, findsOneWidget);
    expect(
        tester.getTopLeft(section).dy,
        greaterThan(
            tester.getTopLeft(find.text(l10n.importTracksTitle).first).dy));
    expect(tester.getTopLeft(section).dy,
        lessThan(tester.getTopLeft(find.text(l10n.strava)).dy));

    await tester.tap(find.text(l10n.garminImportToggle));
    await tester.pumpAndSettle();
    final keyField = find.widgetWithText(TextField, l10n.garminPersonalKey);
    expect(tester.widget<TextField>(keyField).obscureText, isTrue);
    await tester.enterText(keyField, 'test-key');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.garminConnect));
    await tester.pumpAndSettle();

    expect(find.text(l10n.garminConnected), findsOneWidget);
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester
        .tap(find.widgetWithText(OutlinedButton, l10n.garminDisconnect));
    await tester.pumpAndSettle();
    expect(find.text(l10n.garminDisconnected), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));
}
