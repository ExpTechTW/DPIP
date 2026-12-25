import 'dart:typed_data';

const _frameLength = 64;
const _wordsPerFrame = 16;

/// Undoes Steim-1 or, with [steim2], Steim-2: SEED's two ways of storing the
/// differences between samples in as few bits as each of them needs.
///
/// [data] is made of 64-byte frames. The first word of a frame says, in two
/// bits each, how the other fifteen are packed.
///
/// Throws a [FormatException] when the frames hold fewer than [count] samples,
/// use a packing that does not exist, or do not end at the last sample they
/// state.
Float64List decodeSteim(
  ByteData data,
  Endian order,
  int count, {
  required bool steim2,
}) {
  final end = data.lengthInBytes ~/ _frameLength * _frameLength;
  if (end == 0) throw const FormatException('no Steim frame');
  // The first frame also states the first and the last sample.
  final first = data.getInt32(4, order);
  final last = data.getInt32(8, order);

  final samples = Float64List(count);
  var done = 0;
  var value = first;
  void add(int difference) {
    if (done == count) return;
    // The first difference leads up to `first`, from the record before. The
    // sum wraps at 32 bits because the encoder's did.
    if (done > 0) value = (value + difference).toSigned(32);
    samples[done++] = value.toDouble();
  }

  // The differences are packed from the high bits down.
  void unpack(int word, int differences, int bits) {
    for (var i = differences - 1; i >= 0; i--) {
      add((word >> (i * bits)).toSigned(bits));
    }
  }

  for (var frame = 0; frame < end && done < count; frame += _frameLength) {
    final packing = data.getUint32(frame, order);
    for (var i = frame == 0 ? 3 : 1; i < _wordsPerFrame && done < count; i++) {
      final at = frame + i * 4;
      final word = data.getUint32(at, order);
      switch ((packing >> (30 - 2 * i)) & 3) {
        case 0:
          break;
        case 1:
          // Bytes, and Steim-1's halves below, are in the order they are
          // stored, not in that of the word: it matters in little-endian.
          for (var b = 0; b < 4; b++) {
            add(data.getInt8(at + b));
          }
        case 2 when !steim2:
          add(data.getInt16(at, order));
          add(data.getInt16(at + 2, order));
        case 3 when !steim2:
          add(word.toSigned(32));
        case final code:
          // Steim-2 has two more bits of packing at the top of the word.
          final (differences, bits) = switch ((code, word >> 30)) {
            (2, 1) => (1, 30),
            (2, 2) => (2, 15),
            (2, 3) => (3, 10),
            (3, 0) => (5, 6),
            (3, 1) => (6, 5),
            (3, 2) => (7, 4),
            _ => throw const FormatException('unknown Steim-2 packing'),
          };
          unpack(word, differences, bits);
      }
    }
  }
  if (done < count) {
    throw FormatException('Steim frames hold $done samples of $count');
  }
  if (value != last) {
    throw FormatException('Steim data end at $value, not at $last');
  }
  return samples;
}
