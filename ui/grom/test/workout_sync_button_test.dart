import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/auth_storage.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/widgets/workout_sync_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _buttonTooltip = 'Sync workouts';

Widget _screen(
  List<WorkoutSyncSource> sources, {
  VoidCallback? onWorkoutsImported,
}) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WorkoutSyncButton(
          busy: false,
          sources: sources,
          onWorkoutsImported: onWorkoutsImported ?? () {},
        ),
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({tokenStorageKey: 'session'});
  });

  testWidgets('one button for either or both enabled sources', (tester) async {
    final WorkoutSyncSource strava = (
      name: 'Strava',
      run: () async => (imported: 0, message: 'No new workouts found'),
    );
    final WorkoutSyncSource garmin = (
      name: 'Garmin',
      run: () async => (imported: 0, message: 'No new workouts found'),
    );
    for (final sources in <List<WorkoutSyncSource>>[
      [],
      [strava],
      [garmin],
      [strava, garmin],
    ]) {
      await tester.pumpWidget(_screen(sources));
      expect(find.byTooltip(_buttonTooltip),
          sources.isEmpty ? findsNothing : findsOneWidget);
    }
  });

  testWidgets(
      'updates one dialog, continues after failure, and shows one summary',
      (tester) async {
    final strava = Completer<WorkoutSyncResult>();
    final garmin = Completer<WorkoutSyncResult>();
    final calls = <String>[];
    var refreshes = 0;
    await tester.pumpWidget(_screen([
      (
        name: 'Strava',
        run: () {
          calls.add('Strava');
          return strava.future;
        }
      ),
      (
        name: 'Garmin',
        run: () {
          calls.add('Garmin');
          return garmin.future;
        }
      ),
    ], onWorkoutsImported: () => refreshes++));

    await tester.tap(find.byTooltip(_buttonTooltip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, ['Strava']);
    expect(find.text('Syncing workouts from Strava…'), findsOneWidget);
    final button = tester.widget<IconButton>(
      find.byType(IconButton, skipOffstage: false),
    );
    expect(button.onPressed, isNull);

    strava.complete((imported: 0, message: 'Strava sync failed'));
    await tester.pump();
    expect(calls, ['Strava', 'Garmin']);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Syncing workouts from Garmin…'), findsOneWidget);
    expect(refreshes, 0);

    garmin
        .complete((imported: 2, message: 'Imported 2 workouts. Track failed.'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.text('Strava — Strava sync failed\n'
          'Garmin — Imported 2 workouts. Track failed.'),
      findsOneWidget,
    );
    expect(refreshes, 1);
  });

  testWidgets('labels the result when only one source is connected or enabled',
      (tester) async {
    await tester.pumpWidget(_screen([
      (
        name: 'Garmin',
        run: () async => (imported: 0, message: 'Garmin disconnected'),
      ),
    ], onWorkoutsImported: () => fail('No workouts were imported')));
    await tester.tap(find.byTooltip(_buttonTooltip));
    await tester.pumpAndSettle();
    expect(find.text('Garmin — Garmin disconnected'), findsOneWidget);
  });

  testWidgets('session change closes the dialog and skips the next source',
      (tester) async {
    final strava = Completer<WorkoutSyncResult>();
    await tester.pumpWidget(_screen([
      (name: 'Strava', run: () => strava.future),
      (
        name: 'Garmin',
        run: () async {
          fail('Garmin must not run after logout');
        }
      ),
    ], onWorkoutsImported: () => fail('The session has ended')));

    await tester.tap(find.byTooltip(_buttonTooltip));
    await tester.pump();
    await AuthStorage.clear();
    strava.complete((imported: 1, message: 'Imported 1 workout'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });
}
