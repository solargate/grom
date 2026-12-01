import 'dart:typed_data';

import '../services/garmin_api_client.dart';

Future<GarminTrack?> readGarminTrack(String id, Uint8List bytes) async =>
    throw UnsupportedError('Garmin activity import requires Android');
