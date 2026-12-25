import 'dart:typed_data';

import 'package:seedlink/src/mseed/steim.dart';
import 'package:seedlink/src/mseed/stream_id.dart';

/// How a record stores its samples (blockette 1000's encoding byte).
enum SampleEncoding {
  int16(1),
  int32(3),
  float32(4),
  float64(5),
  steim1(10),
  steim2(11);

  const SampleEncoding(this.code);

  final int code;
}

/// One miniSEED 2 data record, decoded.
final class MiniSeedRecord {
  const MiniSeedRecord({
    required this.id,
    required this.start,
    required this.sampleRate,
    required this.encoding,
    required this.samples,
  });

  /// Decodes [bytes], one whole record (512 bytes over SeedLink v3).
  ///
  /// Throws a [FormatException] on anything that is not a data record this
  /// library can decode: a bad header, no blockette 1000, an encoding outside
  /// [SampleEncoding], or Steim frames whose last sample does not match the
  /// one the record states.
  factory MiniSeedRecord.parse(Uint8List bytes) {
    if (bytes.length < _headerLength || !_qualities.contains(bytes[6])) {
      throw const FormatException('not a miniSEED 2 data record');
    }
    final data = ByteData.sublistView(bytes);
    final order = _headerOrder(data);

    SampleEncoding? encoding;
    var dataOrder = order;
    var length = bytes.length;
    var rate = _nominalRate(data.getInt16(32, order), data.getInt16(34, order));
    var micros = 0;
    var previous = 0;
    var at = data.getUint16(46, order);
    while (at != 0) {
      // Only ever forward, so that a damaged chain cannot loop.
      if (at < _headerLength || at <= previous || at + 8 > bytes.length) {
        throw FormatException('blockette at $at after $previous');
      }
      switch (data.getUint16(at, order)) {
        case 100:
          rate = data.getFloat32(at + 4, order);
        case 1000:
          encoding = _encoding(bytes[at + 4]);
          dataOrder = bytes[at + 5] == 0 ? Endian.little : Endian.big;
          length = 1 << bytes[at + 6];
        case 1001:
          micros = data.getInt8(at + 5);
      }
      previous = at;
      at = data.getUint16(at + 2, order);
    }
    if (encoding == null) throw const FormatException('no blockette 1000');

    final offset = data.getUint16(44, order);
    if (length > bytes.length || offset < _headerLength || offset > length) {
      throw FormatException('data at $offset of $length bytes');
    }
    final count = data.getUint16(30, order);
    if (count == 0) throw const FormatException('no samples');
    if (!(rate > 0 && rate.isFinite && count / rate <= _longestSeconds)) {
      throw FormatException('$count samples at $rate Hz');
    }

    String code(int from, int to) =>
        String.fromCharCodes(bytes, from, to).trim();
    return MiniSeedRecord(
      id: StreamId(
        station: code(8, 13),
        location: code(13, 15),
        channel: code(15, 18),
        network: code(18, 20),
      ),
      start: _startTime(data, order).add(Duration(microseconds: micros)),
      sampleRate: rate,
      encoding: encoding,
      samples: _samples(
        ByteData.sublistView(bytes, offset, length),
        dataOrder,
        encoding,
        count,
      ),
    );
  }

  final StreamId id;

  /// Time of the first sample, UTC, to the microsecond where the record says so
  /// (blockette 1001), with an unapplied time correction applied.
  final DateTime start;

  /// Samples per second.
  final double sampleRate;

  final SampleEncoding encoding;

  /// The samples in the digitiser's own unit (counts for integer encodings).
  final Float64List samples;

  /// When the sample after the last one is due: [start] plus the record's
  /// length. A contiguous next record starts here.
  DateTime get end => start.add(
    Duration(microseconds: (samples.length * 1e6 / sampleRate).round()),
  );
}

const _headerLength = 48;

/// What a data record has in its seventh byte: D, R, Q or M.
const _qualities = {0x44, 0x52, 0x51, 0x4d};

/// No record is a year long: one that says so has a damaged rate, and its end
/// could be out of a [DateTime]'s range.
const _longestSeconds = 366 * 86400;

/// The header does not say its own byte order, so it is the one in which the
/// start time makes sense, as libmseed does it.
Endian _headerOrder(ByteData data) {
  for (final order in const [Endian.big, Endian.little]) {
    final year = data.getUint16(20, order);
    final day = data.getUint16(22, order);
    if (year >= 1900 && year <= 2100 && day >= 1 && day <= 366) return order;
  }
  throw const FormatException('no plausible start time');
}

DateTime _startTime(ByteData data, Endian order) {
  final hour = data.getUint8(24);
  final minute = data.getUint8(25);
  final second = data.getUint8(26);
  var ticks = data.getUint16(28, order); // of 0.0001 s
  // 60 is a leap second.
  if (hour > 23 || minute > 59 || second > 60 || ticks > 9999) {
    throw FormatException('start time $hour:$minute:$second.$ticks');
  }
  // Bit 1 of the activity flags: the correction is already in the time.
  if (data.getUint8(36) & 2 == 0) ticks += data.getInt32(40, order);
  return DateTime.utc(
    data.getUint16(20, order),
    1,
    data.getUint16(22, order), // The day of the year; it carries over.
    hour,
    minute,
    second,
  ).add(Duration(microseconds: ticks * 100));
}

/// The rate from the header's factor and multiplier. A negative one divides
/// instead of multiplying.
double _nominalRate(int factor, int multiplier) {
  if (factor == 0 || multiplier == 0) return 0;
  var over = 1;
  var under = 1;
  for (final part in [factor, multiplier]) {
    if (part > 0) {
      over *= part;
    } else {
      under *= -part;
    }
  }
  return over / under;
}

SampleEncoding _encoding(int code) {
  for (final encoding in SampleEncoding.values) {
    if (encoding.code == code) return encoding;
  }
  throw FormatException('encoding $code');
}

Float64List _samples(
  ByteData data,
  Endian order,
  SampleEncoding encoding,
  int count,
) {
  Float64List fixed(int width, num Function(int at) read) {
    if (count * width > data.lengthInBytes) {
      throw FormatException('$count samples in ${data.lengthInBytes} bytes');
    }
    final samples = Float64List(count);
    for (var i = 0; i < count; i++) {
      samples[i] = read(i * width).toDouble();
    }
    return samples;
  }

  return switch (encoding) {
    SampleEncoding.int16 => fixed(2, (at) => data.getInt16(at, order)),
    SampleEncoding.int32 => fixed(4, (at) => data.getInt32(at, order)),
    SampleEncoding.float32 => fixed(4, (at) => data.getFloat32(at, order)),
    SampleEncoding.float64 => fixed(8, (at) => data.getFloat64(at, order)),
    SampleEncoding.steim1 => decodeSteim(data, order, count, steim2: false),
    SampleEncoding.steim2 => decodeSteim(data, order, count, steim2: true),
  };
}
