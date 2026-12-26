/// Streaming `.csv.gz` export and forgiving `.csv.gz` / `.csv` import parsing
/// for the local movement history.
///
/// ## Wire format
///
/// UTF-8 GZIP-compressed CSV with header `t,lat,lng`:
/// - `t`: Unix epoch seconds (integer, UTC)
/// - `lat`, `lng`: decimal degrees at 4 decimal places (~11 m, the native
///   store's exact precision)
///
/// The importer also accepts plain uncompressed `.csv`, Unix millisecond
/// timestamps, or ISO-8601 timestamps so files edited in external tools still
/// round-trip cleanly.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dpip/core/geo/track/location_track.dart';

/// One decoded fix in the native store's integer units: Unix seconds and
/// ten-thousandths of a degree.
typedef RawTrackFix = ({int t, int latE4, int lngE4});

/// Bytes per fix in the little-endian binary merge batch handed to native
/// `LocationTrackStore.merge`: three 64-bit signed integers `(t, latE4, lngE4)`.
const int trackMergeRecordBytes = 24;

/// Exports every fix in the SQLite track at [dbPath] into a `.csv.gz` file at
/// [outputPath] on a background isolate, returning the number of exported fixes.
Future<int> exportTrackCsvGz({
  required String dbPath,
  required String outputPath,
}) => Isolate.run(
  () => exportTrackCsvGzSync(dbPath: dbPath, outputPath: outputPath),
  debugName: 'location track export csv.gz',
);

/// Synchronous implementation of [exportTrackCsvGz] — call off the UI isolate.
int exportTrackCsvGzSync({required String dbPath, required String outputPath}) {
  final raf = File(outputPath).openSync(mode: FileMode.write);
  final gzSink = gzip.encoder.startChunkedConversion(_RafByteSink(raf));
  var count = 0;
  try {
    final buffer = StringBuffer('t,lat,lng\n');
    void flush() {
      if (buffer.isEmpty) return;
      gzSink.add(utf8.encode(buffer.toString()));
      buffer.clear();
    }

    LocationTrack.scan(dbPath, DateTime.utc(1970), (seconds, latE4, lngE4) {
      buffer
        ..write(seconds)
        ..write(',')
        ..write((latE4 / 10000.0).toStringAsFixed(4))
        ..write(',')
        ..write((lngE4 / 10000.0).toStringAsFixed(4))
        ..write('\n');
      count++;
      if (buffer.length >= 64 * 1024) flush();
    });
    flush();
  } finally {
    gzSink.close();
    raf.closeSync();
  }
  return count;
}

/// Parses a `.csv.gz` (or plain `.csv`) file at [inputPath] on a background
/// isolate, sorts and deduplicates the valid fixes, and writes them to
/// [batchOutputPath] as packed little-endian `int64` triples `(t, latE4, lngE4)`
/// ready for native `LocationTrackStore.merge`.
///
/// Returns how many unique valid fixes were written (0 if the file had none).
Future<int> prepareTrackMergeBatch({
  required String inputPath,
  required String batchOutputPath,
}) => Isolate.run(
  () => prepareTrackMergeBatchSync(
    inputPath: inputPath,
    batchOutputPath: batchOutputPath,
  ),
  debugName: 'location track parse csv.gz',
);

/// Synchronous implementation of [prepareTrackMergeBatch] — call off the UI
/// isolate.
int prepareTrackMergeBatchSync({
  required String inputPath,
  required String batchOutputPath,
}) {
  final fixes = parseTrackCsvFileSync(inputPath);
  if (fixes.isEmpty) return 0;

  fixes.sort((a, b) {
    final byT = a.t.compareTo(b.t);
    if (byT != 0) return byT;
    final byLat = a.latE4.compareTo(b.latE4);
    if (byLat != 0) return byLat;
    return a.lngE4.compareTo(b.lngE4);
  });

  // Write deduplicated little-endian (t, latE4, lngE4) int64 triples.
  final raf = File(batchOutputPath).openSync(mode: FileMode.write);
  const chunkRecords = 2048;
  final chunk = ByteData(chunkRecords * trackMergeRecordBytes);
  var buffered = 0;
  var written = 0;
  RawTrackFix? prev;

  void flushChunk() {
    if (buffered == 0) return;
    raf.writeFromSync(
      chunk.buffer.asUint8List(0, buffered * trackMergeRecordBytes),
    );
    buffered = 0;
  }

  try {
    for (final fix in fixes) {
      if (prev != null &&
          prev.t == fix.t &&
          prev.latE4 == fix.latE4 &&
          prev.lngE4 == fix.lngE4) {
        continue;
      }
      prev = fix;
      final offset = buffered * trackMergeRecordBytes;
      chunk
        ..setInt64(offset, fix.t, Endian.little)
        ..setInt64(offset + 8, fix.latE4, Endian.little)
        ..setInt64(offset + 16, fix.lngE4, Endian.little);
      buffered++;
      written++;
      if (buffered == chunkRecords) flushChunk();
    }
    flushChunk();
  } finally {
    raf.closeSync();
  }
  return written;
}

/// Parses a `.csv.gz` or uncompressed `.csv` file into [RawTrackFix] records.
///
/// Automatically detects GZIP by its `0x1F 0x8B` magic header. Malformed lines,
/// empty lines, comment lines (`#…`), and header rows are skipped.
List<RawTrackFix> parseTrackCsvFileSync(String inputPath) {
  final file = File(inputPath);
  if (!file.existsSync()) return const [];
  final raw = file.readAsBytesSync();
  if (raw.isEmpty) return const [];

  final List<int> csvBytes;
  if (raw.length >= 2 && raw[0] == 0x1F && raw[1] == 0x8B) {
    csvBytes = gzip.decode(raw);
  } else {
    csvBytes = raw;
  }
  return parseTrackCsvText(utf8.decode(csvBytes, allowMalformed: true));
}

/// Parses UTF-8 CSV text (`t,lat,lng`) into [RawTrackFix] records.
List<RawTrackFix> parseTrackCsvText(String text) {
  final fixes = <RawTrackFix>[];
  var firstLine = true;
  for (var line in const LineSplitter().convert(text)) {
    if (firstLine) {
      firstLine = false;
      // Strip UTF-8 BOM if present.
      if (line.startsWith('\uFEFF')) line = line.substring(1);
    }
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final parts = trimmed.split(',');
    if (parts.length < 3) continue;

    final t = _parseTimestampSeconds(parts[0].trim());
    final lat = double.tryParse(parts[1].trim());
    final lng = double.tryParse(parts[2].trim());
    if (t == null || lat == null || lng == null) continue;
    if (!lat.isFinite || !lng.isFinite) continue;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
    if (t <= 0) continue;

    fixes.add((
      t: t,
      latE4: (lat * 10000.0).round(),
      lngE4: (lng * 10000.0).round(),
    ));
  }
  return fixes;
}

int? _parseTimestampSeconds(String raw) {
  final integer = int.tryParse(raw);
  if (integer != null) {
    // Values > 1e11 are Unix milliseconds (dates past year 5138 in seconds).
    return integer > 100000000000 ? integer ~/ 1000 : integer;
  }
  final parsed = DateTime.tryParse(raw);
  return parsed == null ? null : parsed.toUtc().millisecondsSinceEpoch ~/ 1000;
}

class _RafByteSink implements Sink<List<int>> {
  _RafByteSink(this._raf);

  final RandomAccessFile _raf;

  @override
  void add(List<int> data) => _raf.writeFromSync(data);

  @override
  void close() {}
}
