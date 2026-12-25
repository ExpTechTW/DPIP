import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';
import 'package:seedlink/src/mseed/steim.dart';

/// One frame: the first sample, the last one, and up to thirteen words, each
/// with its two bits of packing.
ByteData _frame(int first, int last, List<(int packing, int word)> words) {
  final data = ByteData(64)
    ..setInt32(4, first)
    ..setInt32(8, last);
  var control = 0;
  for (final (i, (packing, word)) in words.indexed) {
    control |= packing << (30 - 2 * (i + 3));
    data.setUint32((i + 3) * 4, word);
  }
  return data..setUint32(0, control);
}

int _pack(List<int> values, int bits, {int? top}) {
  var word = top ?? 0;
  if (top != null) word <<= 30 - values.length * bits;
  for (final value in values) {
    word = word << bits | value & ((1 << bits) - 1);
  }
  return word;
}

List<double> _sums(int first, List<int> differences) {
  var value = first;
  return [
    first.toDouble(),
    for (final d in differences) (value = (value + d).toSigned(32)).toDouble(),
  ];
}

Float64List _decode(ByteData data, int count, {bool steim2 = true}) =>
    decodeSteim(data, Endian.big, count, steim2: steim2);

void main() {
  // (Steim-2, packing, top bits, differences, bits)
  const packings = <(bool, int, int?, int, int)>[
    (false, 1, null, 4, 8),
    (false, 2, null, 2, 16),
    (false, 3, null, 1, 32),
    (true, 1, null, 4, 8),
    (true, 2, 1, 1, 30),
    (true, 2, 2, 2, 15),
    (true, 2, 3, 3, 10),
    (true, 3, 0, 5, 6),
    (true, 3, 1, 6, 5),
    (true, 3, 2, 7, 4),
  ];
  for (final (steim2, packing, top, count, bits) in packings) {
    test('Steim-${steim2 ? 2 : 1}: $count differences of $bits bits', () {
      final lowest = -(1 << (bits - 1));
      final highest = -lowest - 1;
      final differences = [
        for (final pattern in [
          [lowest, highest, -1, 0, 1, lowest, highest],
          [highest, lowest, 1, -1, 0, highest, lowest],
        ])
          pattern.take(count).toList(),
      ];
      // Four zeros first: the first difference of all is never used.
      final expected = _sums(5, [0, 0, 0, ...differences.expand((d) => d)]);
      final frame = _frame(5, expected.last.toInt(), [
        (1, 0),
        for (final d in differences) (packing, _pack(d, bits, top: top)),
      ]);
      expect(_decode(frame, expected.length, steim2: steim2), expected);
    });
  }

  test('the first difference belongs to the record before', () {
    final frame = _frame(100, 106, [
      (1, _pack([77, 1, 2, 3], 8)),
    ]);
    expect(_decode(frame, 4), [100, 101, 103, 106]);
  });

  test('later frames have no integration constants', () {
    final frames = Uint8List(128)
      ..setAll(
        0,
        _frame(0, 18, [
          for (var i = 0; i < 13; i++) (i == 0 ? 1 : 0, 0x00010101),
        ]).buffer.asUint8List(),
      );
    ByteData.sublistView(frames)
      ..setUint32(64, 1 << 28 | 1 << 26)
      ..setUint32(68, 0x01020304)
      ..setUint32(72, 0x05000000);
    expect(_decode(ByteData.sublistView(frames), 9), [
      0, 1, 2, 3, 4, 6, 9, 13, 18, //
    ]);
  });

  test('differences after the last sample are not used', () {
    final frame = _frame(1, 3, [
      (1, _pack([0, 1, 1, 99], 8)),
      (2, 0), // Not a Steim-2 packing, but after the end.
    ]);
    expect(_decode(frame, 3), [1, 2, 3]);
  });

  test('libmseed records in little-endian order', () {
    // Written with ObsPy 1.5 (libmseed), byteorder '<'; the samples are the
    // ones that went in.
    const common = [
      1004, 997, 991, 986, 980, 984, 989, 990, 982, 975, 972, 970, 971, 970, //
      962, 951, 957, 964, 949, 936, 934, 930, 942, 942, 939, 936, 946, 951, //
      930, 945, 961, 990, 1008, 994, 982, 991, 1029, 1079, 1173, 1119, 1231, //
      1103, 994, 1115, 1569, 1362, 992, 801, 333, 734, 6064, 8854, 487, //
      -454, -20748, -2839, //
    ];
    for (final (name, encoding, tail) in const [
      ('steim1_le', SampleEncoding.steim1, [-13704113, -265847681, -397695154]),
      ('steim2_le', SampleEncoding.steim2, [-3428158, -66464050, -99425919]),
    ]) {
      final record = MiniSeedRecord.parse(
        File('test/packages/seedlink/fixtures/$name.mseed').readAsBytesSync(),
      );
      expect(record.encoding, encoding);
      expect(record.id.toString(), 'XX.TEST..BHZ');
      expect(record.start, DateTime.utc(2026, 3, 4, 5, 6, 7, 890, 100));
      expect(record.sampleRate, 20);
      expect(record.samples, [...common, ...tail]);
    }
  });

  group('is a FormatException:', () {
    final good = _frame(100, 106, [
      (1, _pack([0, 1, 2, 3], 8)),
    ]);

    test('a last sample that does not match', () {
      good.setInt32(8, 107);
      addTearDown(() => good.setInt32(8, 106));
      expect(() => _decode(good, 4), throwsFormatException);
    });

    test('fewer samples than stated', () {
      expect(() => _decode(good, 5), throwsFormatException);
    });

    test('no whole frame', () {
      final cut = ByteData.sublistView(good, 0, 63);
      expect(() => _decode(cut, 4), throwsFormatException);
    });

    test('a Steim-2 packing that does not exist', () {
      for (final (packing, word) in [(2, 0), (3, 3 << 30)]) {
        final frame = _frame(0, 0, [(packing, word)]);
        expect(() => _decode(frame, 1), throwsFormatException);
      }
    });
  });
}
