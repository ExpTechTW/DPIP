import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dpip/core/geo/track/track_csv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'location_track_fixture.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('track_csv_test');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('exports SQLite track to .csv.gz and parses back identically', () async {
    final dbPath = '${dir.path}/location_track.db';
    final gzPath = '${dir.path}/export.csv.gz';
    final t0 = DateTime.utc(2026, 10, 16, 1).millisecondsSinceEpoch ~/ 1000;
    writeTrackFixture(dbPath, [
      (t0, 25.0330, 121.5654),
      (t0 + 60, 25.0335, 121.5660),
      (t0 + 120, -33.8688, 151.2093),
    ]);

    final exported = await exportTrackCsvGz(dbPath: dbPath, outputPath: gzPath);
    expect(exported, 3);

    // Verify valid GZIP header and readable CSV content.
    final bytes = File(gzPath).readAsBytesSync();
    expect(bytes.take(2), [0x1F, 0x8B]);
    final csv = utf8.decode(gzip.decode(bytes));
    expect(
      csv,
      't,lat,lng\n'
      '$t0,25.0330,121.5654\n'
      '${t0 + 60},25.0335,121.5660\n'
      '${t0 + 120},-33.8688,151.2093\n',
    );

    final parsed = parseTrackCsvFileSync(gzPath);
    expect(parsed, [
      (t: t0, latE4: 250330, lngE4: 1215654),
      (t: t0 + 60, latE4: 250335, lngE4: 1215660),
      (t: t0 + 120, latE4: -338688, lngE4: 1512093),
    ]);
  });

  test(
    'parser accepts plain CSV, ISO-8601, Unix ms, BOM, and ignores bad rows',
    () {
      final fixes = parseTrackCsvText(
        '\uFEFFt,lat,lng\n'
        '# comment line\n'
        '\n'
        '1760583600,25.0330,121.5654\n'
        '1760583660000,25.0335,121.5660\n'
        '2026-10-16T03:02:00Z,25.0340,121.5665\n'
        'bad,25.0,121.5\n'
        '1760583720,99.0,121.5\n'
        '1760583720,25.0,181.0\n'
        '0,25.0,121.5\n',
      );
      expect(fixes, [
        (t: 1760583600, latE4: 250330, lngE4: 1215654),
        (t: 1760583660, latE4: 250335, lngE4: 1215660),
        (
          t: DateTime.utc(2026, 10, 16, 3, 2).millisecondsSinceEpoch ~/ 1000,
          latE4: 250340,
          lngE4: 1215665,
        ),
      ]);
    },
  );

  test('prepareTrackMergeBatch sorts, deduplicates, and packs little-endian int64 triples', () async {
    final csvPath = '${dir.path}/raw.csv';
    final batchPath = '${dir.path}/batch.bin';
    File(csvPath).writeAsStringSync(
      't,lat,lng\n'
      '2000,25.0400,121.5700\n'
      '1000,25.0330,121.5654\n'
      '1000,25.0330,121.5654\n',
    );

    final count = await prepareTrackMergeBatch(
      inputPath: csvPath,
      batchOutputPath: batchPath,
    );
    expect(count, 2);

    final raw = File(batchPath).readAsBytesSync();
    expect(raw.length, 2 * trackMergeRecordBytes);
    final data = ByteData.sublistView(raw);
    expect(data.getInt64(0, Endian.little), 1000);
    expect(data.getInt64(8, Endian.little), 250330);
    expect(data.getInt64(16, Endian.little), 1215654);
    expect(data.getInt64(24, Endian.little), 2000);
    expect(data.getInt64(32, Endian.little), 250400);
    expect(data.getInt64(40, Endian.little), 1215700);
  });
}
