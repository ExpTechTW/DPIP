import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

List<Uint8List> _fixture(String name) {
  final bytes = File('test/packages/seedlink/fixtures/$name.mseed')
      .readAsBytesSync();
  return [
    for (var at = 0; at < bytes.length; at += 512)
      Uint8List.sublistView(bytes, at, at + 512),
  ];
}

/// A 512-byte record of `XX.TEST..BHZ` at 2026-12-25 14:00:00.5 with three
/// int32 samples, 1 -2 3, to be bent by the test.
ByteData _record({
  Endian order = Endian.big,
  Endian dataOrder = Endian.big,
  int factor = 100,
  int multiplier = 1,
}) {
  final bytes = Uint8List(512)
    ..setAll(0, '000001D TEST   BHZXX'.codeUnits)
    ..setAll(24, const [14, 0, 0]);
  final data = ByteData.sublistView(bytes)
    ..setUint16(20, 2026, order)
    ..setUint16(22, 359, order)
    ..setUint16(28, 5000, order)
    ..setUint16(30, 3, order)
    ..setInt16(32, factor, order)
    ..setInt16(34, multiplier, order)
    ..setUint16(44, 64, order)
    ..setUint16(46, 48, order)
    ..setUint16(48, 1000, order);
  bytes
    ..[52] = 3
    ..[53] = dataOrder == Endian.big ? 1 : 0
    ..[54] = 9;
  for (final (i, sample) in [1, -2, 3].indexed) {
    data.setInt32(64 + i * 4, sample, dataOrder);
  }
  return data;
}

/// Adds a blockette of [type] at 56, after blockette 1000.
ByteData _secondBlockette(int type) => _record()
  ..setUint16(50, 56)
  ..setUint16(56, type);

MiniSeedRecord _parse(ByteData data) =>
    MiniSeedRecord.parse(Uint8List.sublistView(data));

final _start = DateTime.utc(2026, 12, 25, 14, 0, 0, 500);

double _sum(MiniSeedRecord record) => record.samples.reduce((a, b) => a + b);

void main() {
  // The expected values are ObsPy's (libmseed), not this decoder's.
  test('int32 records of a real station', () {
    final [a, b] = _fixture('tnn1_int32').map(MiniSeedRecord.parse).toList();
    expect(
      a.id,
      const StreamId(
        network: 'ET',
        station: 'TNN1',
        location: '00',
        channel: 'SHZ',
      ),
    );
    expect(a.start, DateTime.utc(2026, 12, 25, 14, 11, 18, 775));
    expect(a.sampleRate, 50);
    expect(a.encoding, SampleEncoding.int32);
    expect(a.samples, hasLength(20));
    expect(a.samples.take(4), [202532, 219227, 241547, 221005]);
    expect(a.samples.skip(17), [330539, 331894, 312140]);
    expect(_sum(a), 4452756);
    expect(a.end, b.start);
    expect(b.start, DateTime.utc(2026, 12, 25, 14, 11, 19, 175));
    expect(b.samples.first, 288538);
    expect(_sum(b), 3025412);
  });

  test('Steim-2 records of a real station', () {
    final [a, b] = _fixture('tato_steim2').map(MiniSeedRecord.parse).toList();
    expect(a.id.toString(), 'IU.TATO.10.BH1');
    expect(a.start, DateTime.utc(2026, 12, 25, 14, 19, 5, 119, 538));
    expect(a.sampleRate, 40);
    expect(a.encoding, SampleEncoding.steim2);
    expect(a.samples, hasLength(308));
    expect(a.samples.take(4), [-2764, -2847, -2896, -2866]);
    expect(a.samples.skip(305), [-12031, -11872, -11683]);
    expect(_sum(a), -491471);
    expect(a.end, a.start.add(const Duration(milliseconds: 7700)));
    expect(b.id.channel, 'BH2');
    expect(b.start, DateTime.utc(2026, 12, 25, 14, 19, 6, 694, 538));
    expect(b.samples, hasLength(290));
    expect(b.samples.take(4), [12506, 12362, 12156, 11820]);
    expect(_sum(b), 39187);
  });

  test('header and data each have a byte order of their own', () {
    for (final order in [Endian.big, Endian.little]) {
      for (final dataOrder in [Endian.big, Endian.little]) {
        final record = _parse(_record(order: order, dataOrder: dataOrder));
        expect(record.id.toString(), 'XX.TEST..BHZ');
        expect(record.start, _start);
        expect(record.sampleRate, 100);
        expect(record.samples, [1, -2, 3]);
        expect(record.end, _start.add(const Duration(milliseconds: 30)));
      }
    }
  });

  test('the other fixed-width encodings', () {
    final data = _record();
    data.setUint8(52, 1);
    for (final (i, v) in [-32768, 32767, -1].indexed) {
      data.setInt16(64 + i * 2, v);
    }
    expect(_parse(data).samples, [-32768, 32767, -1]);
    data.setUint8(52, 4);
    for (final (i, v) in [0.5, -1.25, 1e10].indexed) {
      data.setFloat32(64 + i * 4, v);
    }
    expect(_parse(data).samples, [0.5, -1.25, 1e10]);
    data.setUint8(52, 5);
    for (final (i, v) in [0.1, -1e-300, 1e300].indexed) {
      data.setFloat64(64 + i * 8, v);
    }
    expect(_parse(data).samples, [0.1, -1e-300, 1e300]);
  });

  test('sample rate from factor and multiplier', () {
    for (final (factor, multiplier, rate) in [
      (20, 5, 100.0),
      (1000, -3, 1000 / 3),
      (-10, 1, 0.1),
      (-3, 100, 100 / 3),
      (-10, -10, 0.01),
    ]) {
      final record = _parse(_record(factor: factor, multiplier: multiplier));
      expect(record.sampleRate, rate, reason: '$factor $multiplier');
    }
  });

  test('blockette 100 has the actual sample rate', () {
    final data = _secondBlockette(100)..setFloat32(60, 99.5);
    expect(_parse(data).sampleRate, 99.5);
  });

  test('blockette 1001 has the microseconds, which can be negative', () {
    final data = _secondBlockette(1001)..setInt8(61, 38);
    expect(_parse(data).start, _start.add(const Duration(microseconds: 38)));
    data.setInt8(61, -50);
    expect(
      _parse(data).start,
      _start.subtract(const Duration(microseconds: 50)),
    );
  });

  test('blockettes of no interest are passed over', () {
    final data = _record()
      ..setUint16(48, 500)
      ..setUint16(50, 56)
      ..setUint16(56, 1000)
      ..setUint8(60, 3)
      ..setUint8(61, 1)
      ..setUint8(62, 9);
    expect(_parse(data).samples, [1, -2, 3]);
  });

  test('a time correction is applied unless it already was', () {
    final data = _record()..setInt32(40, -12345);
    expect(
      _parse(data).start,
      _start.subtract(const Duration(microseconds: 1234500)),
    );
    data.setUint8(36, 2);
    expect(_parse(data).start, _start);
  });

  test('a leap second and the last day of the year carry over', () {
    final data = _record()
      ..setUint16(22, 365)
      ..setUint8(24, 23)
      ..setUint8(25, 59)
      ..setUint8(26, 60);
    expect(_parse(data).start, DateTime.utc(2027, 1, 1, 0, 0, 0, 500));
  });

  group('is a FormatException:', () {
    final bent = <String, void Function(ByteData)>{
      'not a data record': (d) => d.setUint8(6, 0x56), // V: a volume header
      'an impossible year': (d) => d.setUint16(20, 0),
      'an impossible hour': (d) => d.setUint8(24, 24),
      'no blockettes': (d) => d.setUint16(46, 0),
      'no blockette 1000': (d) => d.setUint16(48, 1001),
      'a blockette inside the header': (d) => d.setUint16(46, 20),
      'a blockette outside the record': (d) => d.setUint16(46, 505),
      'a chain that points at itself': (d) => d.setUint16(50, 48),
      'a chain that runs back': (d) => d
        ..setUint16(50, 56)
        ..setUint16(58, 48),
      'an encoding this cannot decode': (d) => d.setUint8(52, 30),
      'a record longer than the bytes': (d) => d.setUint8(54, 12),
      'an absurd record length': (d) => d.setUint8(54, 63),
      'data inside the header': (d) => d.setUint16(44, 32),
      'data outside the record': (d) => d.setUint16(44, 513),
      'more samples than fit': (d) => d.setUint16(30, 113),
      'no samples': (d) => d.setUint16(30, 0),
      'no sample rate': (d) => d.setUint16(32, 0),
      'a blockette 100 that is not a rate': (d) => d
        ..setUint16(50, 56)
        ..setUint16(56, 100)
        ..setFloat32(60, double.nan),
      'years of samples': (d) => d
        ..setInt16(32, -32767)
        ..setInt16(34, -32767),
    };
    bent.forEach((name, bend) {
      test(name, () {
        final data = _record();
        expect(_parse(data).samples, hasLength(3));
        bend(data);
        expect(() => _parse(data), throwsFormatException);
      });
    });
  });

  test('damaged input never ends in anything but a FormatException', () {
    final random = Random(1225);
    final records = [
      ..._fixture('tnn1_int32'),
      ..._fixture('tato_steim2'),
      Uint8List.sublistView(_record(order: Endian.little)),
    ];
    var decoded = 0;
    void tryParse(Uint8List bytes) {
      try {
        // The end is worked out from the header too.
        MiniSeedRecord.parse(bytes).end;
        decoded++;
      } on FormatException {
        // What it should be.
      }
    }

    for (final record in records) {
      for (var length = 0; length < record.length; length++) {
        tryParse(Uint8List.sublistView(record, 0, length));
      }
      for (var i = 0; i < 20000; i++) {
        final damaged = Uint8List.fromList(record);
        for (var flips = 1 + random.nextInt(4); flips > 0; flips--) {
          // Mostly in the header and the blockettes, where it matters most.
          final at = random.nextInt(random.nextBool() ? 80 : 512);
          damaged[at] ^= 1 << random.nextInt(8);
        }
        tryParse(damaged);
      }
      for (var i = 0; i < 5000; i++) {
        final damaged = Uint8List.fromList(record);
        for (var at = 20 + random.nextInt(60); at < 512; at++) {
          if (random.nextInt(4) == 0) damaged[at] = random.nextInt(256);
        }
        tryParse(damaged);
      }
    }
    for (var i = 0; i < 5000; i++) {
      tryParse(
        Uint8List.fromList([
          for (var at = 0; at < 512; at++) random.nextInt(256),
        ]),
      );
    }
    expect(decoded, greaterThan(1000));
  });
}
