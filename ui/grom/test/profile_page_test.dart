import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/api_request.dart';
import 'package:grom/app_theme.dart';
import 'package:grom/auth_storage.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/pages/profile_page.dart';
import 'package:grom/server_storage.dart';
import 'package:grom/widgets/sport_type_toggle.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget wrap(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(body: child),
  );
}

Map<String, dynamic> meJson() {
  return {
    'id': 'u1',
    'nickname': 'alice',
    'name': 'Alice',
    'email': 'alice@example.com',
    'has_avatar': false,
  };
}

Map<String, dynamic> followerJson({
  required String nickname,
  String? name,
}) {
  return {
    'follower_handle': '$nickname@grom.example',
    'follower_nickname': nickname,
    'follower_name': name ?? nickname,
    'follower_is_local': true,
    'follower_has_avatar': false,
  };
}

Map<String, dynamic> followingJson({
  required String nickname,
  required String status,
  String? name,
}) {
  return {
    'id': 'f-$nickname',
    'target_handle': '$nickname@grom.example',
    'target_nickname': nickname,
    'target_name': name ?? nickname,
    'target_is_local': true,
    'target_has_avatar': false,
    'status': status,
  };
}

MockClient profileClient({
  List<Map<String, dynamic>> followers = const [],
  List<Map<String, dynamic>> following = const [],
  int? Function()? totalWorkouts,
  Map<String, dynamic> Function()? weeklyStats,
}) {
  return MockClient((request) async {
    if (request.url.path == '/api/v1/auth/me') {
      return http.Response(
        jsonEncode(meJson()),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path == '/api/v1/social/followers') {
      return http.Response(
        jsonEncode(followers),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path == '/api/v1/social/following') {
      return http.Response(
        jsonEncode(following),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path == '/api/v1/profile') {
      final total = totalWorkouts?.call();
      return http.Response(
        jsonEncode({if (total != null) 'total_workouts': total}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path == '/api/v1/users/alice/weekly-stats' &&
        weeklyStats != null) {
      return http.Response(jsonEncode(weeklyStats()), 200);
    }
    return http.Response('not found', 404);
  });
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ServerStorage.saveBaseUrl('https://grom.example');
    await AuthStorage.saveToken('session-token');
  });

  tearDown(() async {
    await AuthStorage.clear();
    await ServerStorage.clear();
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('shows the saved workout total at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var total = 0;
      final api = ApiRequest(client: profileClient(totalWorkouts: () => total));
      Widget page(int refreshToken) => wrap(ProfilePage(
            nickname: 'alice',
            api: api,
            workoutRefreshToken: refreshToken,
          ));

      await tester.pumpWidget(page(0));
      await tester.pumpAndSettle();
      expect(find.text('Total workouts: 0'), findsOneWidget);

      total = 12;
      await tester.pumpWidget(page(1));
      await tester.pumpAndSettle();
      expect(find.text('Total workouts: 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'weekly chart switches metrics and selects an empty week at 320 px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var runDistance = 5000;
    var requests = 0;
    final api = ApiRequest(client: profileClient(
      weeklyStats: () {
        requests++;
        return {
          'used_sport_types': ['Run', 'WeightTraining'],
          'weeks': [
            for (var i = 0; i < 12; i++)
              {
                'start_date': DateTime.utc(2026, 9, 14 + i * 7)
                    .toIso8601String()
                    .substring(0, 10),
                'duration_seconds': i == 11 ? 10800 : 0,
                'by_sport': {
                  if (i == 11) ...{
                    'Run': {
                      'distance_m': runDistance,
                      'duration_seconds': 7200,
                    },
                    'WeightTraining': {
                      'distance_m': 0,
                      'duration_seconds': 3600,
                    },
                  },
                },
              },
          ],
        };
      },
    ));
    Widget page(int refreshToken) => wrap(ProfilePage(
          nickname: 'alice',
          api: api,
          workoutRefreshToken: refreshToken,
        ));
    final chartFinder = find.byType(LineChart);
    LineChartData chart() => tester.widget<LineChart>(chartFinder).data;

    await tester.pumpWidget(page(0));
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsNothing);
    expect(find.text('Nov 30, 2026 – Dec 6, 2026'), findsOneWidget);
    expect(chart().lineBarsData.single.spots, hasLength(12));
    expect(chart().lineBarsData.single.spots.last.y, 3);

    await tester.tap(find.text('Run'));
    await tester.pump();
    expect(chartFinder, findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(chart().lineBarsData.single.spots.last.y, 5);
    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('2h 0m'), findsOneWidget);

    final rect = tester.getRect(chartFinder);
    await tester.tapAt(Offset(rect.left + 8, rect.top + 20));
    await tester.pumpAndSettle();
    expect(chart().extraLinesData.verticalLines.single.x, 0);
    expect(find.text('Sep 14, 2026 – Sep 20, 2026'), findsOneWidget);

    final sportRow = find.byType(SingleChildScrollView);
    await tester.drag(sportRow, const Offset(-250, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weight Training'));
    await tester.pumpAndSettle();
    expect(chart().lineBarsData.single.spots.last.y, 1);
    expect(chart().extraLinesData.verticalLines.single.x, 0);
    expect(find.text('Distance'), findsNothing);
    expect(requests, 1);

    runDistance = 8000;
    await tester.pumpWidget(page(1));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(chart().extraLinesData.verticalLines.single.x, 0);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(chart().lineBarsData.single.spots.last.y, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the workout total when the server omits it',
      (tester) async {
    await tester.pumpWidget(wrap(ProfilePage(
      nickname: 'alice',
      api: ApiRequest(client: profileClient()),
    )));
    await tester.pumpAndSettle();
    expect(find.text('alice'), findsOneWidget);
    expect(find.textContaining('Total workouts'), findsNothing);
  });

  testWidgets('weekly sport order follows the server and resets removed sport',
      (tester) async {
    var sports = ['Run', 'Ride'];
    final api = ApiRequest(
        client: profileClient(
      weeklyStats: () => {
        'used_sport_types': sports,
        'weeks': [
          for (var i = 0; i < 12; i++)
            {
              'start_date': DateTime.utc(2026, 9, 14 + i * 7)
                  .toIso8601String()
                  .substring(0, 10),
              'duration_seconds': 0,
              'by_sport': <String, Object>{},
            },
        ],
      },
    ));
    Widget page(int token) => wrap(ProfilePage(
          nickname: 'alice',
          api: api,
          workoutRefreshToken: token,
        ));
    List<(String, bool)> buttons() => tester
        .widgetList<SportTypeToggleButton>(find.byType(SportTypeToggleButton))
        .map((button) => (button.sportTypeId, button.selected))
        .toList();

    await tester.pumpWidget(page(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(buttons(), [('Run', true), ('Ride', false)]);

    sports = ['Ride', 'Run'];
    await tester.pumpWidget(page(1));
    await tester.pumpAndSettle();
    expect(buttons(), [('Ride', false), ('Run', true)]);

    sports = ['Ride'];
    await tester.pumpWidget(page(2));
    await tester.pumpAndSettle();
    expect(buttons(), [('Ride', false)]);
    expect(
      tester
          .widgetList<SportFilterButton>(find.byType(SportFilterButton))
          .first
          .selected,
      isTrue,
    );
  });

  testWidgets('shows follower and following count cards', (tester) async {
    final client = profileClient(
      followers: [
        followerJson(nickname: 'bob'),
        followerJson(nickname: 'carol'),
      ],
      following: [
        followingJson(nickname: 'dave', status: 'active'),
        followingJson(nickname: 'erin', status: 'pending'),
        followingJson(nickname: 'frank', status: 'active'),
      ],
    );

    await tester.pumpWidget(
      wrap(
        ProfilePage(
          nickname: 'alice',
          api: ApiRequest(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Followers: 2'), findsOneWidget);
    // Pending is excluded from the following count.
    expect(find.text('Following: 2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Following: 2')).dx,
      lessThan(tester.getTopLeft(find.text('Followers: 2')).dx),
    );
    expect(find.text('bob'), findsNothing);
    expect(find.text('dave'), findsNothing);
  });

  testWidgets('followers card opens dialog with list', (tester) async {
    final client = profileClient(
      followers: [
        followerJson(nickname: 'bob', name: 'Bob'),
      ],
    );

    await tester.pumpWidget(
      wrap(
        ProfilePage(
          nickname: 'alice',
          api: ApiRequest(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Followers: 1'));
    await tester.pumpAndSettle();

    expect(find.text('Followers'), findsWidgets);
    expect(find.text('bob'), findsOneWidget);
    expect(find.text('Bob · bob@grom.example'), findsOneWidget);
  });

  testWidgets('following dialog includes pending with label', (tester) async {
    final client = profileClient(
      following: [
        followingJson(nickname: 'dave', status: 'active', name: 'Dave'),
        followingJson(nickname: 'erin', status: 'pending', name: 'Erin'),
      ],
    );

    await tester.pumpWidget(
      wrap(
        ProfilePage(
          nickname: 'alice',
          api: ApiRequest(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Following: 1'), findsOneWidget);

    await tester.tap(find.text('Following: 1'));
    await tester.pumpAndSettle();

    expect(find.text('dave'), findsOneWidget);
    expect(find.text('erin'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });

  testWidgets('empty followers dialog shows empty message', (tester) async {
    final client = profileClient();

    await tester.pumpWidget(
      wrap(
        ProfilePage(
          nickname: 'alice',
          api: ApiRequest(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Followers: 0'), findsOneWidget);
    expect(find.text('Following: 0'), findsOneWidget);

    await tester.tap(find.text('Followers: 0'));
    await tester.pumpAndSettle();

    expect(find.text('No followers'), findsOneWidget);
  });

  testWidgets('empty following dialog shows empty message', (tester) async {
    final client = profileClient();

    await tester.pumpWidget(
      wrap(
        ProfilePage(
          nickname: 'alice',
          api: ApiRequest(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Following: 0'));
    await tester.pumpAndSettle();

    expect(find.text('No following'), findsOneWidget);
  });
}
