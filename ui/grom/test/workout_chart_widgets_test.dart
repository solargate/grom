import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/app_theme.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/models/workout_cadence.dart';
import 'package:grom/models/workout_heartrate.dart';
import 'package:grom/models/workout_pace.dart';
import 'package:grom/models/workout_speed.dart';
import 'package:grom/widgets/workout_cadence_chart.dart';
import 'package:grom/widgets/workout_heartrate_chart.dart';
import 'package:grom/widgets/workout_pace_chart.dart';
import 'package:grom/widgets/workout_speed_chart.dart';

Widget wrap(Widget child) {
  return MaterialApp(
    theme: buildAppTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

WorkoutPaceChart paceChartForSpeeds(
  List<double> speeds, {
  double? paceAvgSec,
  double? paceBestSec,
}) {
  final start = DateTime.utc(2026, 7, 8, 10);
  return WorkoutPaceChart(
    samples: paceSamplesFromSpeed([
      for (var i = 0; i < speeds.length; i++)
        WorkoutSpeedSample(
          time: start.add(Duration(minutes: i)),
          speedKmh: speeds[i],
          distanceM: i * 100.0,
        ),
    ]),
    paceAvgSec: paceAvgSec,
    paceBestSec: paceBestSec,
  );
}

LineChartData paceChartData(WidgetTester tester) =>
    tester.widget<LineChart>(find.byType(LineChart)).data;

void main() {
  testWidgets('WorkoutSpeedChart hides when fewer than 2 samples', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutSpeedChart(
          samples: [
            WorkoutSpeedSample(
              time: DateTime.utc(2026, 7, 8, 10),
              speedKmh: 10,
              distanceM: 0,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(SizedBox), findsWidgets);
  });

  testWidgets('WorkoutPaceChart hides when fewer than 2 samples', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutPaceChart(
          samples: [
            WorkoutPaceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              paceSecPerKm: 360,
              distanceM: 0,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Pace'), findsNothing);
  });

  testWidgets('WorkoutPaceChart renders samples and avg/best rows', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutPaceChart(
          samples: [
            WorkoutPaceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              paceSecPerKm: 360,
              distanceM: 0,
            ),
            WorkoutPaceSample(
              time: DateTime.utc(2026, 7, 8, 10, 1),
              paceSecPerKm: 300,
              distanceM: 200,
            ),
          ],
          paceAvgSec: 330,
          paceBestSec: 300,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(WorkoutPaceChart), findsOneWidget);
    expect(find.text('Pace'), findsOneWidget);
    expect(find.text('Avg. pace'), findsOneWidget);
    expect(find.text('Best pace'), findsOneWidget);
    expect(find.text('5:30 /km'), findsOneWidget);
    expect(find.text('5:00 /km'), findsOneWidget);
  });

  testWidgets('Pace chart breaks at a near-zero walking speed', (tester) async {
    await tester.pumpWidget(
      wrap(
        paceChartForSpeeds(
          [6.71, 5.1, 0.09, 4.48, 4],
          paceAvgSec: 804,
          paceBestSec: 537,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minY, -930);
    expect(chart.maxY, closeTo(-3600 / 6.71 + 30, 0.001));
    expect(line.spots.map((spot) => spot.isNull() ? null : spot.x), [
      0,
      0.1,
      null,
      0.3,
      0.4,
    ]);
    expect(line.belowBarData.show, isTrue);
    expect(find.text('13:24 /km'), findsOneWidget);
    expect(find.text('8:57 /km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pace chart shows isolated points on both sides of a gap', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(paceChartForSpeeds([6, 0.09, 4])));

    final line = paceChartData(tester).lineBarsData.single;
    expect(line.spots[1], FlSpot.nullSpot);
    expect(line.dotData.show, isTrue);
    expect(line.dotData.checkToShowDot(line.spots.first, line), isTrue);
    expect(line.dotData.checkToShowDot(line.spots.last, line), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pace chart keeps the full distance through edge outliers', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(paceChartForSpeeds([0.09, ...List<double>.filled(20, 4), 0.08])),
    );

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minX, 0);
    expect(chart.maxX, 2.1);
    expect(chart.minY, -930);
    expect(line.spots.first, FlSpot.nullSpot);
    expect(line.spots.last, FlSpot.nullSpot);
    expect(line.dotData.show, isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final (name, speeds, slowest) in [
    ('walking', [6.0, 4.0, 5.0], 4.0),
    ('running', [10.0, 12.0, 11.0], 10.0),
    ('a slowdown at 30 min/km', [12.0, 2.0, 12.0], 2.0),
    ('sustained slow movement', [4.0, 0.9, 0.8, 4.0], 0.8),
    ('two points', [6.0, 0.09], 0.09),
  ]) {
    testWidgets('Pace chart keeps the slow end of $name', (tester) async {
      await tester.pumpWidget(wrap(paceChartForSpeeds(speeds)));

      final chart = paceChartData(tester);
      expect(chart.minY, closeTo(-3600 / slowest - 30, 0.001));
      expect(chart.lineBarsData.single.spots,
          everyElement(isNot(FlSpot.nullSpot)));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('WorkoutHeartRateChart hides when fewer than 2 samples', (tester) async {
    await tester.pumpWidget(
      wrap(
        const WorkoutHeartRateChart(
          samples: [],
          hasGps: false,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('WorkoutHeartRateChart renders with GPS samples', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutHeartRateChart(
          samples: [
            WorkoutHeartRateSample(
              time: DateTime.utc(2026, 7, 8, 10),
              heartRateBpm: 120,
              distanceM: 0,
            ),
            WorkoutHeartRateSample(
              time: DateTime.utc(2026, 7, 8, 10, 1),
              heartRateBpm: 140,
              distanceM: 200,
            ),
          ],
          hasGps: true,
          heartRateAvg: 130,
          heartRateMax: 140,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(WorkoutHeartRateChart), findsOneWidget);
  });

  testWidgets('WorkoutCadenceChart hides when fewer than 2 samples', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutCadenceChart(
          samples: [
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              cadence: 80,
            ),
          ],
          hasGps: false,
          sportType: 'Ride',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Cadence'), findsNothing);
  });

  testWidgets('WorkoutCadenceChart hides for Wheelchair', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutCadenceChart(
          samples: [
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              cadence: 80,
            ),
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10, 1),
              cadence: 90,
            ),
          ],
          hasGps: false,
          sportType: 'Wheelchair',
        ),
      ),
    );
    expect(find.text('Cadence'), findsNothing);
  });

  testWidgets('WorkoutCadenceChart renders with display ×2 for Run', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutCadenceChart(
          samples: [
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              cadence: 80,
              distanceM: 0,
            ),
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10, 1),
              cadence: 90,
              distanceM: 200,
            ),
          ],
          hasGps: true,
          sportType: 'Run',
          cadenceAvg: 85,
          cadenceMax: 90,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(WorkoutCadenceChart), findsOneWidget);
    expect(find.text('Cadence'), findsOneWidget);
    expect(find.text('Avg. cadence'), findsOneWidget);
    expect(find.text('Max. cadence'), findsOneWidget);
    expect(find.text('170 spm'), findsOneWidget);
    expect(find.text('180 spm'), findsOneWidget);
  });

  testWidgets('WorkoutCadenceChart renders rpm for Ride without ×2', (tester) async {
    await tester.pumpWidget(
      wrap(
        WorkoutCadenceChart(
          samples: [
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10),
              cadence: 80,
              distanceM: 0,
            ),
            WorkoutCadenceSample(
              time: DateTime.utc(2026, 7, 8, 10, 1),
              cadence: 90,
              distanceM: 200,
            ),
          ],
          hasGps: true,
          sportType: 'Ride',
          cadenceAvg: 85,
          cadenceMax: 90,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Cadence'), findsOneWidget);
    expect(find.text('85 rpm'), findsOneWidget);
    expect(find.text('90 rpm'), findsOneWidget);
    expect(find.textContaining('spm'), findsNothing);
  });
}
