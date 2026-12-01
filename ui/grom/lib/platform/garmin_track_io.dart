import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import '../services/garmin_api_client.dart';

Future<GarminTrack?> readGarminTrack(String id, Uint8List bytes) =>
    compute(_readGarminTrack, (id, bytes));

GarminTrack? _readGarminTrack((String, Uint8List) input) {
  final (id, bytes) = input;
  try {
    final directory = ZipDirectory()..read(InputMemoryStream(bytes));
    final entries = directory.fileHeaders;
    if (directory.filePosition < 0 ||
        directory.numberOfThisDisk != 0 ||
        directory.diskWithTheStartOfTheCentralDirectory != 0 ||
        directory.centralDirectoryOffset < 0 ||
        directory.centralDirectoryOffset + directory.centralDirectorySize >
            directory.filePosition ||
        entries.length != directory.totalCentralDirectoryEntries) {
      throw const FormatException('Invalid Garmin ZIP directory');
    }

    final files = entries.where((entry) =>
        !entry.filename.endsWith('/') && !entry.filename.endsWith(r'\'));
    for (final extension in ['fit', 'gpx']) {
      final candidates = files
          .where(
              (entry) => entry.filename.toLowerCase().endsWith('.$extension'))
          .toList();
      if (candidates.isEmpty) continue;
      final named = candidates.where((entry) {
        final name = entry.filename.split(RegExp(r'[/\\]')).last.toLowerCase();
        return name == '${id}_activity.$extension' || name == '$id.$extension';
      }).toList();
      final matches = named.isEmpty ? candidates : named;
      if (matches.length != 1) {
        throw const FormatException('Ambiguous Garmin activity file');
      }
      final track = _readEntry(matches.single, garminMaxTrackBytes);
      if (track.isEmpty) throw const FormatException('Empty Garmin track');
      return (filename: 'garmin_$id.$extension', bytes: track);
    }

    // Before falling back to the summary, verify that unsupported files
    // have a valid archive payload within the same decompression budget.
    var remaining = garminMaxTrackBytes;
    for (final entry in files) {
      remaining -= _readEntry(entry, remaining).length;
    }
    return null;
  } catch (_) {
    throw const GarminException(GarminProblem.track);
  }
}

Uint8List _readEntry(ZipFileHeader entry, int maxBytes) {
  final file = entry.file;
  final size = entry.uncompressedSize;
  final fileType = (entry.externalFileAttributes >> 16) & 0xf000;
  if (file == null ||
      file.filename != entry.filename ||
      fileType == 0xa000 || // symbolic link
      (entry.generalPurposeBitFlag | file.flags) & 1 != 0 ||
      size < 0 ||
      size > maxBytes) {
    throw const FormatException('Invalid or oversized Garmin ZIP entry');
  }
  final compressed = file.getRawContent();
  if (compressed.length != entry.compressedSize) {
    throw const FormatException('Truncated Garmin ZIP entry');
  }

  final Uint8List bytes;
  switch (entry.compressionMethod) {
    case ZipFile.zipCompressionStore:
      bytes = compressed;
    case ZipFile.zipCompressionDeflate:
      final output = _BoundedBytes(size);
      final sink = ZLibCodec(raw: true).decoder.startChunkedConversion(output);
      const chunkSize = 1024;
      for (var start = 0; start < compressed.length; start += chunkSize) {
        final end = (start + chunkSize).clamp(0, compressed.length);
        sink.addSlice(compressed, start, end, end == compressed.length);
      }
      if (compressed.isEmpty) sink.close();
      bytes = output.bytes.takeBytes();
    default:
      throw const FormatException('Unsupported Garmin ZIP compression');
  }
  if (bytes.length != size || getCrc32(bytes) != entry.crc32) {
    throw const FormatException('Invalid Garmin ZIP checksum or size');
  }
  return bytes;
}

class _BoundedBytes extends ByteConversionSink {
  _BoundedBytes(this.maxBytes);

  final int maxBytes;
  final bytes = BytesBuilder(copy: false);

  @override
  void add(List<int> chunk) {
    if (bytes.length + chunk.length > maxBytes) {
      throw const FormatException('Oversized Garmin ZIP entry');
    }
    bytes.add(chunk);
  }

  @override
  void close() {}
}
