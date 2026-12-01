const garminExternalIdName = 'garmin';

class GarminActivity {
  GarminActivity({
    required this.id,
    required this.details,
    required this.listEntry,
  }) {
    if (activityId(details) != id) {
      throw const FormatException('Garmin activity ID mismatch');
    }
  }

  final String id;
  final Map<String, dynamic> details;
  final Map<String, dynamic> listEntry;

  static String activityId(Map<String, dynamic> json) {
    final raw = json['activityId'];
    if (raw is! int && raw is! String) {
      throw const FormatException('Missing Garmin activity ID');
    }
    final id = raw.toString();
    if (!RegExp(r'^[1-9][0-9]*$').hasMatch(id)) {
      throw const FormatException('Invalid Garmin activity ID');
    }
    return id;
  }

  Map<String, dynamic> get _metadata => _map(details['metadataDTO']);
  Map<String, dynamic> get _summary => _map(details['summaryDTO']);

  bool get isPublic =>
      _map(details['accessControlRuleDTO'])['typeKey'] == 'public';

  bool get isMultiSportParent =>
      details['isMultiSportParent'] == true ||
      (_metadata['childIds'] is List &&
          (_metadata['childIds'] as List).isNotEmpty) ||
      listEntry['parent'] == true;

  bool get isManual => _metadata['manualActivity'] == true;

  String? get sportType {
    final key = _map(details['activityTypeDTO'])['typeKey'] ??
        _map(listEntry['activityType'])['typeKey'];
    return _sportTypes[key];
  }

  DateTime? get startDate {
    final raw =
        _text(_summary['startTimeGMT']) ?? _text(listEntry['startTimeGMT']);
    if (raw == null) return null;
    final iso = raw.replaceFirst(' ', 'T');
    final hasOffset = RegExp(r'(?:[Zz]|[+-]\d{2}:?\d{2})$').hasMatch(iso);
    if (!iso.contains('T')) return null;
    return DateTime.tryParse(hasOffset ? iso : '${iso}Z')?.toUtc();
  }

  Map<String, String> createFields({
    required String sport,
    required DateTime start,
    required bool hasTrack,
  }) {
    final fields = <String, String>{
      'name': _text(details['activityName']) ??
          _text(listEntry['activityName']) ??
          'Garmin $id',
      'sport_type': sport,
      'start_date': start.toUtc().toIso8601String(),
      'duration_seconds': '0',
      'external_id_name': garminExternalIdName,
      'external_id_id': id,
      'device': 'Garmin',
      if (_text(details['description']) case final description?)
        'description': description,
    };

    num? metric(String key) {
      return _nonnegative(_summary[key]) ?? _nonnegative(listEntry[key]);
    }

    void add(String field, num? value, {bool integer = false}) {
      if (value != null && value.isFinite) {
        fields[field] = integer ? value.round().toString() : value.toString();
      }
    }

    final moving = metric('movingDuration');
    add('duration_seconds',
        moving != null && moving > 0 ? moving : metric('duration'),
        integer: true);
    add('duration_total_seconds',
        metric('elapsedDuration') ?? metric('duration'),
        integer: true);
    add('distance', metric('distance'));
    final averageSpeed = metric('averageSpeed');
    final maxSpeed = metric('maxSpeed');
    add('speed_avg_kmh', averageSpeed == null ? null : averageSpeed * 3.6);
    add('speed_max_kmh', maxSpeed == null ? null : maxSpeed * 3.6);
    add('elevation_gain', metric('elevationGain'));
    add('heart_rate_avg', metric('averageHR'), integer: true);
    add('heart_rate_max', metric('maxHR'), integer: true);
    add('watts_avg', metric('averagePower'), integer: true);
    add('watts_max', metric('maxPower'), integer: true);
    add('calories', metric('calories'), integer: true);

    // Grom uses the original device units for cadence when a track is present.
    if (!hasTrack) {
      add('cadence_avg',
          metric('averageBikeCadence') ?? metric('averageRunCadence'),
          integer: true);
      add('cadence_max', metric('maxBikeCadence') ?? metric('maxRunCadence'),
          integer: true);
    }
    return fields;
  }
}

Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const {};

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

num? _nonnegative(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value : null;

const _sportTypes = <String, String>{
  'running': 'Run',
  'treadmill_running': 'Run',
  'indoor_running': 'Run',
  'track_running': 'Run',
  'virtual_running': 'Run',
  'trail_running': 'TrailRun',
  'ultra_run': 'TrailRun',
  'walking': 'Walk',
  'casual_walking': 'Walk',
  'speed_walking': 'Walk',
  'indoor_walking': 'Walk',
  'nordic_walking': 'NordicWalk',
  'hiking': 'Hike',
  'wheelchair_push_run': 'Wheelchair',
  'wheelchair_push_walk': 'Wheelchair',
  'cycling': 'Ride',
  'road_biking': 'Ride',
  'indoor_cycling': 'Ride',
  'virtual_ride': 'Ride',
  'track_cycling': 'Ride',
  'bmx': 'Ride',
  'cyclocross': 'Ride',
  'commuting': 'Ride',
  'touring': 'Ride',
  'recumbent': 'Ride',
  'mountain_biking': 'MountainBikeRide',
  'downhill_biking': 'MountainBikeRide',
  'gravel_cycling': 'GravelRide',
  'e_bike_fitness': 'EBikeRide',
  'e_bike_mountain': 'EMountainBikeRide',
  'handcycling': 'Handcycle',
  'indoor_handcycling': 'Handcycle',
  'strength_training': 'WeightTraining',
  'hiit': 'HIIT',
  'indoor_cardio': 'Workout',
  'fitness_equipment': 'Workout',
  'training': 'Workout',
  'swimming': 'Swim',
  'lap_swimming': 'Swim',
  'open_water_swimming': 'Swim',
  'paddling': 'Canoeing',
  'kayaking': 'Kayaking',
  'stand_up_paddleboarding': 'SUP',
  'surfing': 'Surfing',
  'rowing': 'Rowing',
  'indoor_rowing': 'Rowing',
  'windsurfing': 'Windsurf',
  'kiteboarding': 'Kitesurf',
  'sailing': 'Sail',
  'cross_country_skiing': 'NordicSki',
  'cross_country_skiing_classic': 'NordicSki',
  'cross_country_skiing_skating': 'NordicSki',
  'resort_skiing': 'AlpineSki',
  'downhill_skiing': 'AlpineSki',
  'snowboarding': 'Snowboard',
  'resort_snowboarding': 'Snowboard',
  'backcountry_skiing': 'BackcountrySki',
  'snowshoeing': 'Snowshoe',
  'ice_skating': 'IceSkate',
  'ice_hockey': 'IceHockey',
  'soccer': 'Soccer',
  'basketball': 'Basketball',
  'volleyball': 'Volleyball',
  'cricket': 'Cricket',
  'tennis': 'Tennis',
  'padel': 'Padel',
  'pickleball': 'Pickleball',
  'racquetball': 'Racquetball',
  'squash': 'Squash',
  'badminton': 'Badminton',
  'table_tennis': 'TableTennis',
  'golf': 'Golf',
  'elliptical': 'Elliptical',
  'inline_skating': 'InlineSkate',
  'skateboarding': 'Skateboard',
  'stair_climbing': 'StairStepper',
  'indoor_climbing': 'RockClimbing',
  'rock_climbing': 'RockClimbing',
  'bouldering': 'RockClimbing',
  'yoga': 'Yoga',
  'dance': 'Dance',
  'pilates': 'Pilates',
};
