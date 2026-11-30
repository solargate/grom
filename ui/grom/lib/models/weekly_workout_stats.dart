class WeeklyWorkoutStats {
  WeeklyWorkoutStats.fromJson(Map<String, dynamic> json)
      : usedSportTypes =
            (json['used_sport_types'] as List<dynamic>).cast<String>(),
        weeks = (json['weeks'] as List<dynamic>)
            .map((week) =>
                WorkoutWeekStats.fromJson(week as Map<String, dynamic>))
            .toList() {
    if (weeks.length != 12) {
      throw const FormatException('Expected 12 workout weeks');
    }
  }

  final List<String> usedSportTypes;
  final List<WorkoutWeekStats> weeks;
}

class WorkoutWeekStats {
  WorkoutWeekStats.fromJson(Map<String, dynamic> json)
      : start = DateTime.parse("${json['start_date']}T00:00:00Z"),
        durationSeconds = json['duration_seconds'] as int,
        bySport = (json['by_sport'] as Map<String, dynamic>).map(
          (id, totals) => MapEntry(
            id,
            SportWeekStats.fromJson(totals as Map<String, dynamic>),
          ),
        );

  final DateTime start;
  final int durationSeconds;
  final Map<String, SportWeekStats> bySport;

  int durationFor(String? sport) =>
      sport == null ? durationSeconds : bySport[sport]?.durationSeconds ?? 0;

  double distanceFor(String? sport) => bySport[sport]?.distanceM ?? 0;
}

class SportWeekStats {
  SportWeekStats.fromJson(Map<String, dynamic> json)
      : durationSeconds = json['duration_seconds'] as int,
        distanceM = (json['distance_m'] as num).toDouble();

  final int durationSeconds;
  final double distanceM;
}
