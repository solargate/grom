import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/platform/garmin_track_io.dart';
import 'package:grom/services/garmin_api_client.dart';

Uint8List _zip(Map<String, List<int>> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.add(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

final _trackError = throwsA(isA<GarminException>().having(
  (error) => error.problem,
  'problem',
  GarminProblem.track,
));

void main() {
  test('selects the activity FIT and preserves its original bytes', () async {
    final fit = File('../../testdata/tracks/1-ride.fit').readAsBytesSync();
    final track = await readGarminTrack(
        '123',
        _zip({
          'garmin/123_ACTIVITY.fit': fit,
          'extra.fit': [9],
          '123.gpx': [2],
        }));

    expect(track?.filename, 'garmin_123.fit');
    expect(track?.bytes, fit);
  });

  test('uses a single GPX and returns no track for a valid TCX archive',
      () async {
    final gpx = File('../../testdata/tracks/1-sample.gpx').readAsBytesSync();
    final track = await readGarminTrack('123', _zip({'original.GPX': gpx}));
    expect(track?.filename, 'garmin_123.gpx');
    expect(track?.bytes, gpx);

    final noTrack = await readGarminTrack(
        '123',
        _zip({
          '123.tcx': [1, 2]
        }));
    expect(noTrack, isNull);
  });

  test('rejects malformed, corrupt, and ambiguous archives', () async {
    await expectLater(readGarminTrack('123', Uint8List(20)), _trackError);
    await expectLater(
        readGarminTrack(
            '123',
            _zip({
              'first.fit': [1],
              'second.fit': [2],
            })),
        _trackError);

    final badCrc = _zip({'123.fit': List.filled(100, 1)});
    final directory = ZipDirectory()..read(InputMemoryStream(badCrc));
    badCrc[directory.centralDirectoryOffset + 16] ^= 0xff;
    await expectLater(readGarminTrack('123', badCrc), _trackError);
  });

  test('bounds declared and actual uncompressed entries', () async {
    final oversized = _zip({
      '123.fit': Uint8List(garminMaxTrackBytes + 1),
    });
    await expectLater(readGarminTrack('123', oversized), _trackError);

    final understated = _zip({'123.fit': Uint8List(256 << 10)});
    final directory = ZipDirectory()..read(InputMemoryStream(understated));
    ByteData.sublistView(understated).setUint32(
      directory.centralDirectoryOffset + 24,
      200,
      Endian.little,
    );
    await expectLater(readGarminTrack('123', understated), _trackError);
  });
}
