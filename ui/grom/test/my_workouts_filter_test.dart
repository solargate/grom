import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/api_request.dart';
import 'package:grom/auth_storage.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/models/my_workouts_layout.dart';
import 'package:grom/pages/home_page.dart';
import 'package:grom/server_storage.dart';
import 'package:grom/widgets/sport_type_toggle.dart';
import 'package:grom/widgets/workout_feed_list.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthStorage.clear();
    await ServerStorage.clear();
  });

  testWidgets('Home applies the latest sport list and keeps filter selection',
      (tester) async {
    await AuthStorage.saveToken('tok');
    await ServerStorage.saveBaseUrl('https://grom.example');

    final stale = Completer<http.Response>();
    http.Response jsonResponse(Object body) => http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
    http.Response profile(List<String> sports) =>
        jsonResponse({'used_sport_types': sports});

    var profileRequests = 0;
    String? requestedSports;
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/profile':
          return switch (++profileRequests) {
            1 => profile(['Run', 'Ride', 'Walk']),
            2 => stale.future,
            _ => profile(['Walk', 'Swim', 'Ride']),
          };
        case '/api/v1/social/following':
          return jsonResponse([]);
        case '/api/v1/workouts':
          requestedSports = request.url.queryParameters['sport_types'];
          return jsonResponse({'items': [], 'has_more': false});
        default:
          throw StateError('Unexpected request ${request.url}');
      }
    });
    final api = ApiRequest(client: client);
    SportFilterChrome? chrome;
    Widget page(int refreshToken) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: HomePage(
              nickname: 'alice',
              refreshToken: refreshToken,
              api: api,
              onSportFilterChromeChanged: (value) => chrome = value,
            ),
          ),
        );

    await tester.pumpWidget(page(0));
    await tester.pumpAndSettle();
    chrome!.onToggle();
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate(
      (w) => w is SportTypeToggleButton && w.sportTypeId == 'Ride',
    ));
    await tester.pumpAndSettle();
    expect(requestedSports, 'Run,Walk');

    await tester.pumpWidget(page(1));
    await tester.pump();
    expect(profileRequests, 2);
    await tester.pumpWidget(page(2));
    await tester.pumpAndSettle();
    expect(profileRequests, 3);

    void expectUpdatedFilter() {
      final buttons = tester.widgetList<SportTypeToggleButton>(
        find.byType(SportTypeToggleButton),
      );
      expect(buttons.map((button) => button.sportTypeId),
          ['Walk', 'Swim', 'Ride']);
      expect(buttons.map((button) => button.selected), [true, true, false]);
      expect(requestedSports, 'Walk,Swim');
    }

    expectUpdatedFilter();
    stale.complete(profile(['Run', 'Ride', 'Walk']));
    await tester.pumpAndSettle();
    expectUpdatedFilter();
  });

  testWidgets('WorkoutFeedList sends sport_types when filter provided',
      (tester) async {
    await AuthStorage.saveToken('tok');
    await ServerStorage.saveBaseUrl('https://grom.example');

    String? capturedSportTypes;
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/workouts');
      capturedSportTypes = request.url.queryParameters['sport_types'];
      return http.Response(
        jsonEncode({'items': <dynamic>[], 'has_more': false}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: WorkoutFeedList(
            nickname: 'alice',
            scope: 'own',
            scrollController: scroll,
            refreshToken: 0,
            federationEnabled: false,
            layout: MyWorkoutsLayout.list,
            sportTypes: const ['Run', 'Ride'],
            onWorkoutTap: (_) {},
            onPhotoTap: (_, __) {},
            api: ApiRequest(client: client),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(capturedSportTypes, 'Run,Ride');
  });

  testWidgets('WorkoutFeedList sends empty sport_types for empty filter',
      (tester) async {
    await AuthStorage.saveToken('tok');
    await ServerStorage.saveBaseUrl('https://grom.example');

    String? capturedSportTypes;
    final client = MockClient((request) async {
      capturedSportTypes = request.url.queryParameters['sport_types'];
      return http.Response(
        jsonEncode({'items': <dynamic>[], 'has_more': false}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: WorkoutFeedList(
            nickname: 'alice',
            scope: 'own',
            scrollController: scroll,
            refreshToken: 0,
            federationEnabled: false,
            layout: MyWorkoutsLayout.list,
            sportTypes: const [],
            onWorkoutTap: (_) {},
            onPhotoTap: (_, __) {},
            api: ApiRequest(client: client),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(capturedSportTypes, '');
  });
}
