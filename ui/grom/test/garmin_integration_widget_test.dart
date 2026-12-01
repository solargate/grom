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
          if (request.headers['Authorization'] == 'ApiKey rejected-key') {
            return http.Response('', 401);
          }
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
    await tester.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final page = MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ExternalIntegrationsTab(garmin: service)),
    );
    await tester.pumpWidget(page);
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
    expect(find.text(l10n.garminGetKey), findsOneWidget);
    expect(find.textContaining('Grom imports public Garmin activities'),
        findsNothing);
    final keyField = find.widgetWithText(TextField, l10n.garminPersonalKey);
    final limitField = find.widgetWithText(TextField, 'Workouts per sync');
    expect(lookupAppLocalizations(const Locale('ru')).apiSyncLimitLabel,
        'Тренировок за sync');
    for (final field in [keyField, limitField]) {
      expect(tester.widget<TextField>(field).decoration!.border,
          isA<OutlineInputBorder>());
    }
    expect(tester.getSize(keyField).width, tester.getSize(limitField).width);
    expect(tester.takeException(), isNull);
    expect(tester.widget<TextField>(keyField).obscureText, isTrue);
    expect(tester.widget<TextField>(limitField).decoration!.suffixIcon, isNull);
    await tester.enterText(limitField, '25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(service.limit, 25);
    await tester.enterText(limitField, '26');
    await tester.pump();
    await tester.tap(keyField);
    await tester.pumpAndSettle();
    expect(service.limit, 26);
    await tester.enterText(keyField, 'test-key');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.garminConnect));
    await tester.pumpAndSettle();

    expect(find.text(l10n.garminConnected), findsOneWidget);
    void expectSavedKey() {
      final field = tester.widget<TextField>(keyField);
      expect(field.controller!.text, 'test-key');
      expect(field.obscureText, isTrue);
      final editable = tester.state<EditableTextState>(
        find.descendant(of: keyField, matching: find.byType(EditableText)),
      );
      expect(editable.renderEditable.text!.toPlainText(),
          isNot(contains('test-key')));
    }

    expectSavedKey();
    await tester.enterText(keyField, 'rejected-key');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.garminConnect));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(keyField).controller!.text, 'rejected-key');
    expect(service.savedPersonalKey, 'test-key');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(page);
    await tester.pumpAndSettle();
    expectSavedKey();

    final toggle = find.text(l10n.garminImportToggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(keyField, findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expectSavedKey();

    for (final account in [
      (server: 'https://grom.test', userId: 'other'),
      (server: 'https://other.test', userId: 'owner'),
    ]) {
      await service.useAccount(account);
      await service.setEnabled(true);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    }
    await service.useAccount((server: 'https://grom.test', userId: 'owner'));
    await tester.pumpAndSettle();
    expectSavedKey();
    await tester
        .tap(find.widgetWithText(OutlinedButton, l10n.garminDisconnect));
    await tester.pumpAndSettle();
    expect(find.text(l10n.garminDisconnected), findsOneWidget);
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    expect(service.savedPersonalKey, isNull);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));
}
