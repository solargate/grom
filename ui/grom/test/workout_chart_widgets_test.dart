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
  List<double>? distancesM,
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
          distanceM: distancesM?[i] ?? i * 100.0,
        ),
    ]),
    paceAvgSec: paceAvgSec,
    paceBestSec: paceBestSec,
  );
}

WorkoutPaceChart paceChartForWalkingWithStops() {
  final walkingSpeeds = [
    6.71,
    for (var i = 0; i < 459; i++) 4.1 + (i % 52) / 26,
  ];
  // These 40 near-stationary samples put the old 95th percentile at 120 min/km.
  final stoppingSpeeds = [
    ...List<double>.filled(25, 0.5),
    ...List<double>.filled(13, 0.2),
    0.09,
    0.09,
  ];
  const walkingStepM = 3756 / 459;
  const stopStartM = 199 * walkingStepM;
  return paceChartForSpeeds(
    [
      ...walkingSpeeds.take(200),
      ...stoppingSpeeds,
      ...walkingSpeeds.skip(200),
    ],
    distancesM: [
      for (var i = 0; i < 200; i++) i * walkingStepM,
      for (var i = 1; i <= stoppingSpeeds.length; i++) stopStartM + i * 0.1,
      for (var i = 200; i < walkingSpeeds.length; i++) i * walkingStepM + 4,
    ],
    paceAvgSec: 804,
    paceBestSec: 537,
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

  testWidgets('Pace chart skips a near-zero walking speed', (tester) async {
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
    expect(line.spots.map((spot) => spot.x), [0, 0.1, 0.3, 0.4]);
    expect(find.text('13:24 /km'), findsOneWidget);
    expect(find.text('8:57 /km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pace chart connects its two remaining readings', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(paceChartForSpeeds([6, 0.09, 4])));

    final line = paceChartData(tester).lineBarsData.single;
    expect(line.spots, const [FlSpot(0, -600), FlSpot(0.2, -900)]);
    expect(line.dotData.show, isFalse);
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
    expect(line.spots, hasLength(20));
    expect(line.spots.first.x, 0.1);
    expect(line.spots.last.x, 2.0);
    expect(line.dotData.show, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Repeated near-stops leave a continuous walking chart', (
    tester,
  ) async {
    final walking = paceChartForWalkingWithStops();
    await tester.pumpWidget(wrap(walking));
    await tester.pumpAndSettle();

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minY, closeTo(-3600 / 4.1 - 30, 0.001));
    expect(chart.maxY, closeTo(-3600 / 6.71 + 30, 0.001));
    expect(chart.maxX, closeTo(3.76, 0.001));
    expect(line.spots, hasLength(460));
    expect(line.spots, everyElement(isNot(FlSpot.nullSpot)));
    expect(line.spots[199].x, walking.samples[199].distanceKm);
    expect(line.spots[200].x, walking.samples[240].distanceKm);
    expect(line.belowBarData.show, isTrue);
    expect(line.belowBarData.color, line.color);
    expect(find.text('13:24 /km'), findsOneWidget);
    expect(find.text('8:57 /km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Most samples can be stops without setting the pace scale', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        paceChartForSpeeds(
          [5, 5, ...List<double>.filled(21, 0.2), 4, 5],
          distancesM: [
            0,
            100,
            for (var i = 1; i <= 21; i++) 100 + i / 10,
            200,
            300,
          ],
        ),
      ),
    );

    final chart = paceChartData(tester);
    expect(chart.minY, -930);
    expect(
      chart.lineBarsData.single.spots.map((spot) => spot.x),
      [0, 0.1, 0.2, 0.3],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('The pace scale adapts when most of the distance is slow', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        paceChartForSpeeds(
          [4, 4, 4, 0.9, 0.8, 0.9, 0.2, 0.2, 4, 4, 4],
          distancesM: [0, 5, 10, 20, 160, 300, 300.2, 300.4, 310, 315, 320],
        ),
      ),
    );

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minY, closeTo(-3600 / 0.8 - 30, 0.001));
    expect(line.spots, hasLength(9));
    expect(line.spots[4], const FlSpot(0.16, -4500));
    expect(line.spots[5].x, 0.3);
    expect(line.spots[6].x, 0.31);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Two pace samples can contain a near-stop', (tester) async {
    await tester.pumpWidget(wrap(paceChartForSpeeds([6, 0.09])));

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minY, -630);
    expect(chart.maxX, 0.1);
    expect(line.spots, const [FlSpot(0, -600)]);
    expect(line.dotData.show, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pace chart uses the lower median without distance progress', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(paceChartForSpeeds([6, 0.2, 4, 0.09], distancesM: [0, 0, 0, 0])),
    );

    final chart = paceChartData(tester);
    final line = chart.lineBarsData.single;
    expect(chart.minY, -930);
    expect(chart.maxX, 0.1);
    expect(line.spots, const [FlSpot(0, -600), FlSpot(0, -900)]);
    expect(tester.takeException(), isNull);
  });

  for (final (name, speeds, slowest) in [
    ('walking', [6.0, 4.0, 5.0], 4.0),
    ('running', [10.0, 12.0, 11.0], 10.0),
    ('a slowdown at 30 min/km', [12.0, 2.0, 12.0], 2.0),
  ]) {
    testWidgets('Pace chart keeps the slow end of $name', (tester) async {
      await tester.pumpWidget(wrap(paceChartForSpeeds(speeds)));

      final chart = paceChartData(tester);
      expect(chart.minY, closeTo(-3600 / slowest - 30, 0.001));
      expect(chart.lineBarsData.single.spots, hasLength(speeds.length));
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
