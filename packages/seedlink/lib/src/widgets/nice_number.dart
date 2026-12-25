import 'dart:math' as math;

/// The smallest of 1, 2 or 5 times a power of ten that is not below [value],
/// which must be positive.
double niceCeil(double value) {
  final decade = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  for (final factor in const [1, 2, 5]) {
    // The slack keeps a value that is a step already from going one up.
    if (value <= decade * factor * (1 + 1e-9)) return decade * factor;
  }
  return decade * 10;
}
