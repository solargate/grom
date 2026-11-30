import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/l10n/sport_type_localizations.dart';
import 'package:intl/intl.dart';

import '../api_request.dart';
import '../models/sport_types.dart';
import '../models/weekly_workout_stats.dart';
import 'sport_type_toggle.dart';

class ProfileWeeklyStats extends StatefulWidget {
  const ProfileWeeklyStats({
    super.key,
    required this.api,
    required this.token,
    required this.handle,
    this.refreshToken = 0,
  });

  final ApiRequest api;
  final String token;
  final String handle;
  final int refreshToken;

  @override
  State<ProfileWeeklyStats> createState() => ProfileWeeklyStatsState();
}

class ProfileWeeklyStatsState extends State<ProfileWeeklyStats> {
  WeeklyWorkoutStats? _stats;
  DateTime? _selectedWeek;
  String? _sport;
  int _request = 0;
  bool _loading = true;
  bool _failed = false;
  final _sportScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(covariant ProfileWeeklyStats oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changedUser = oldWidget.handle != widget.handle ||
        oldWidget.token != widget.token ||
        oldWidget.api != widget.api;
    if (changedUser) {
      _stats = null;
      _selectedWeek = null;
      _sport = null;
      if (_sportScroll.hasClients) _sportScroll.jumpTo(0);
    }
    if (changedUser || oldWidget.refreshToken != widget.refreshToken) reload();
  }

  @override
  void dispose() {
    _sportScroll.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final stats = await widget.api.getUserWeeklyStats(
        token: widget.token,
        handle: widget.handle,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _stats = stats;
        if (stats != null && !stats.usedSportTypes.contains(_sport)) {
          _sport = null;
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final stats = _stats;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stats != null && !_failed) ...[
              _buildStats(context, stats),
              if (_loading) const LinearProgressIndicator(),
            ] else ...[
              if (_loading)
                const LinearProgressIndicator()
              else if (_failed) ...[
                Text(l10n.weeklyStatsLoadFailed),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(onPressed: reload, child: Text(l10n.retry)),
                ),
              ] else
                Text(l10n.weeklyStatsUnavailable),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStats(BuildContext context, WeeklyWorkoutStats stats) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final sport = _sport;
    final distance = sport != null &&
        switch (sportTypeById(sport)?.category) {
          SportCategory.foot ||
          SportCategory.cycle ||
          SportCategory.water ||
          SportCategory.winter =>
            true,
          _ => false,
        };
    final color =
        sport == null ? theme.colorScheme.primary : sportTypeColor(sport);
    final lastIndex = stats.weeks.length - 1;
    final index = stats.weeks.indexWhere((week) => week.start == _selectedWeek);
    final selected = index < 0 ? lastIndex : index;
    final week = stats.weeks[selected];
    final dateFormat = DateFormat.yMMMd(l10n.localeName);
    final range = l10n.weeklyStatsDateRange(
      dateFormat.format(week.start),
      dateFormat.format(week.start.add(const Duration(days: 6))),
    );
    final animation = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {
            ...ScrollConfiguration.of(context).dragDevices,
            PointerDeviceKind.mouse,
          }),
          child: SingleChildScrollView(
            controller: _sportScroll,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                SportFilterButton(
                  label: l10n.weeklyStatsAllSports,
                  icon: Icons.sports,
                  color: theme.colorScheme.primary,
                  selected: sport == null,
                  onTap: () => setState(() => _sport = null),
                ),
                for (final id in stats.usedSportTypes) ...[
                  const SizedBox(width: 8),
                  SportTypeToggleButton(
                    sportTypeId: id,
                    selected: sport == id,
                    onSelected: (_) => setState(() => _sport = id),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selected == lastIndex)
                Text(l10n.weeklyStatsThisWeek,
                    style: theme.textTheme.titleMedium),
              Text(range, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  if (distance)
                    _WeekValue(
                      label: l10n.workoutDistance,
                      value: formatDistance(l10n, week.distanceFor(sport)),
                    ),
                  _WeekValue(
                    label: l10n.workoutDuration,
                    value: formatDuration(l10n, week.durationFor(sport)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: animation,
          child: _WeeklyChart(
            key: ValueKey(distance),
            weeks: stats.weeks,
            sport: sport,
            distance: distance,
            color: color,
            selected: selected,
            animation: animation,
            onSelect: (index) {
              if (_sport == sport && _stats == stats) {
                setState(() => _selectedWeek = stats.weeks[index].start);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _WeekValue extends StatelessWidget {
  const _WeekValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      );
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({
    super.key,
    required this.weeks,
    required this.sport,
    required this.distance,
    required this.color,
    required this.selected,
    required this.animation,
    required this.onSelect,
  });

  final List<WorkoutWeekStats> weeks;
  final String? sport;
  final bool distance;
  final Color color;
  final int selected;
  final Duration animation;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final number = NumberFormat.decimalPattern(l10n.localeName)
      ..maximumFractionDigits = 2;
    final month = DateFormat.MMM(l10n.localeName);
    // Keep time in hours across all time series so values can be interpolated.
    final spots = [
      for (final (i, week) in weeks.indexed)
        FlSpot(
          i.toDouble(),
          distance
              ? week.distanceFor(sport) / 1000
              : week.durationFor(sport) / 3600,
        ),
    ];
    final peak = spots.map((spot) => spot.y).reduce(math.max);
    final interval = _tickInterval(peak);
    final monthTicks = <int>{
      if (weeks[0].start.month == weeks[2].start.month) 0,
      for (var i = 1; i < weeks.length; i++)
        if (weeks[i].start.month != weeks[i - 1].start.month) i,
    };
    final onSurface = theme.colorScheme.onSurface;
    final textStyle = theme.textTheme.bodySmall;
    return SizedBox(
      height: 188,
      child: LineChart(
        LineChartData(
          minX: -0.35,
          maxX: weeks.length - 0.65,
          minY: 0,
          maxY: interval * 3,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) => FlLine(
                color: theme.dividerColor.withValues(alpha: 0.35),
                strokeWidth: 1),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          titlesData: FlTitlesData(
            leftTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 65,
                interval: interval,
                getTitlesWidget: (value, meta) {
                  final formatted = number.format(value);
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta,
                        distanceFromEdge: 0),
                    child: Text(
                      distance
                          ? l10n.distanceKilometers(formatted)
                          : l10n.weeklyStatsHours(formatted),
                      style: textStyle,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                minIncluded: false,
                maxIncluded: false,
                getTitlesWidget: (value, meta) {
                  final i = value.round();
                  if (!monthTicks.contains(i)) return const SizedBox.shrink();
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta,
                        distanceFromEdge: 0),
                    child: Text(month.format(weeks[i].start), style: textStyle),
                  );
                },
              ),
            ),
          ),
          extraLinesData: ExtraLinesData(
            extraLinesOnTop: false,
            verticalLines: [
              VerticalLine(
                  x: selected.toDouble(),
                  color: onSurface.withValues(alpha: 0.6),
                  strokeWidth: 1.5),
            ],
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              color: color,
              barWidth: 2.5,
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.3),
                    color.withValues(alpha: 0.04)
                  ],
                ),
              ),
              dotData: FlDotData(
                getDotPainter: (_, __, bar, i) {
                  final spotColor = bar.color ?? color;
                  return FlDotCirclePainter(
                    radius: i == selected ? 5 : 3,
                    color:
                        i == selected ? spotColor : theme.colorScheme.surface,
                    strokeWidth: 2,
                    strokeColor: spotColor,
                  );
                },
              ),
            ),
          ],
          lineTouchData: LineTouchData(
            handleBuiltInTouches: false,
            touchSpotThreshold: double.infinity,
            mouseCursorResolver: (_, __) => SystemMouseCursors.click,
            touchCallback: (event, response) {
              final spots = response?.lineBarSpots;
              if (event is FlTapUpEvent && spots != null && spots.isNotEmpty) {
                onSelect(spots.first.spotIndex);
              }
            },
          ),
        ),
        duration: animation,
        curve: Curves.easeInOut,
      ),
    );
  }

  double _tickInterval(double peak) {
    if (peak == 0) return 1;
    final step = math.max(peak / 3, 0.01);
    final magnitude =
        math.pow(10, (math.log(step) / math.ln10).floor()).toDouble();
    return [1, 2, 5, 10].firstWhere((factor) => magnitude * factor >= step) *
        magnitude;
  }
}
