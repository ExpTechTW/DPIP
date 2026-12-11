/// Band-pass used for the displayed waveform: 5 high-pass biquads, then
/// 5 low-pass biquads, with all 12 pure-gain sections collapsed into one
/// scalar multiplier. [apply] takes one sample in gal and returns gal.
library;

import 'dart:typed_data';

// Product of the 5 HPF and 5 LPF scalar gain stages (linear time-invariant
// cascades commute with scalar multiplication):
//   HPF gains: 0.9769037485204 * 0.9424328308459 * 0.9149691441131 *
//              0.8959987277275 * 0.8863374802187
//   LPF gains: 0.8063260828207 * 0.8764452158503 * 0.8131516681065 *
//              1.228277124762 * 0.00431639855615
const double _totalGain =
    (0.9769037485204 *
        0.9424328308459 *
        0.9149691441131 *
        0.8959987277275 *
        0.8863374802187) *
    (0.8063260828207 *
        0.8764452158503 *
        0.8131516681065 *
        1.228277124762 *
        0.00431639855615);

// 5 HPF biquads: every numerator is [1, -2, 1]; denominator is [1, a1, a2].
const double _hpfA1_0 = -1.946073828052, _hpfA2_0 = 0.9615411660298;
const double _hpfA1_1 = -1.877404882092, _hpfA2_1 = 0.8923264412918;
const double _hpfA1_2 = -1.822694925196, _hpfA2_2 = 0.837181651256;
const double _hpfA1_3 = -1.78490427193, _hpfA2_3 = 0.7990906389804;
const double _hpfA1_4 = -1.765658260281, _hpfA2_4 = 0.7796916605933;

// 5 LPF biquads: every numerator is [1, b1, 1]; denominator is [1, a1, a2].
const double _lpfB1_0 = -0.3349099821478,
    _lpfA1_0 = -0.6719798550872,
    _lpfA2_0 = 0.938845023254;
const double _lpfB1_1 = -0.08269016387548,
    _lpfA1_1 = -0.8264759910073,
    _lpfA2_1 = 0.8561761588872;
const double _lpfB1_2 = 0.5521204464881,
    _lpfA1_2 = -1.10962299915,
    _lpfA2_2 = 0.7141202529829;
const double _lpfB1_3 = 1.705652561121,
    _lpfA1_3 = -1.413006561919,
    _lpfA2_3 = 0.5638384962434;
const double _lpfB1_4 = -0.4218227257396,
    _lpfA1_4 = -0.6139497794955,
    _lpfA2_4 = 0.9834048810788;

/// High-pass cascade followed by the low-pass cascade.
final class SeismicBandPass {
  // Flat delay memory for the 10 biquad sections (z1, z2 per section).
  final Float64List _z = Float64List(20);

  /// Filters one sample. The high-pass cascade runs first, then the low-pass.
  double apply(double x) {
    final z = _z;
    var v = x * _totalGain;

    // 5 HPF biquads with b = [1, -2, 1].
    var y = v + z[0];
    z[0] = -2.0 * v - _hpfA1_0 * y + z[1];
    z[1] = v - _hpfA2_0 * y;
    v = y;

    y = v + z[2];
    z[2] = -2.0 * v - _hpfA1_1 * y + z[3];
    z[3] = v - _hpfA2_1 * y;
    v = y;

    y = v + z[4];
    z[4] = -2.0 * v - _hpfA1_2 * y + z[5];
    z[5] = v - _hpfA2_2 * y;
    v = y;

    y = v + z[6];
    z[6] = -2.0 * v - _hpfA1_3 * y + z[7];
    z[7] = v - _hpfA2_3 * y;
    v = y;

    y = v + z[8];
    z[8] = -2.0 * v - _hpfA1_4 * y + z[9];
    z[9] = v - _hpfA2_4 * y;
    v = y;

    // 5 LPF biquads with b = [1, b1, 1].
    y = v + z[10];
    z[10] = _lpfB1_0 * v - _lpfA1_0 * y + z[11];
    z[11] = v - _lpfA2_0 * y;
    v = y;

    y = v + z[12];
    z[12] = _lpfB1_1 * v - _lpfA1_1 * y + z[13];
    z[13] = v - _lpfA2_1 * y;
    v = y;

    y = v + z[14];
    z[14] = _lpfB1_2 * v - _lpfA1_2 * y + z[15];
    z[15] = v - _lpfA2_2 * y;
    v = y;

    y = v + z[16];
    z[16] = _lpfB1_3 * v - _lpfA1_3 * y + z[17];
    z[17] = v - _lpfA2_3 * y;
    v = y;

    y = v + z[18];
    z[18] = _lpfB1_4 * v - _lpfA1_4 * y + z[19];
    z[19] = v - _lpfA2_4 * y;
    return y;
  }

  /// Clears the delay memory of both cascades. Coefficients stay in place.
  void reset() {
    _z.fillRange(0, 20, 0.0);
  }
}
