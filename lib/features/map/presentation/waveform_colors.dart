/// The colours of the spectrogram layer: those of Swarm, the USGS's
/// waveform viewer, which is what a seismologist expects to see.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:material_ui/material_ui.dart';

/// Swarm's palette. Not theme roles: blue for calm and red for strong is what
/// makes a spectrogram readable at a glance, whatever the app's own hue is.
abstract final class WaveformColors {
  /// Swarm's spectrogram palette (`Jet2` in volcano-core, CC0), calm to strong.
  static List<Color> get ramp => [for (final color in _jet) color.vision];

  static const _jet = [
    Color(0xFF000080),
    Color(0xFF0000FF),
    Color(0xFF0080FF),
    Color(0xFF00FFFF),
    Color(0xFF80FF80),
    Color(0xFFFFFF00),
    Color(0xFFFF8000),
    Color(0xFFFF0000),
    Color(0xFF800000),
  ];

  /// The waveform's line. Swarm has pure blue on a near-white plot; that cannot
  /// be made out on a dark one, which gets the palette's next blue.
  static Color trace(Brightness brightness) =>
      _jet[brightness == Brightness.dark ? 2 : 1].vision;

  /// The levels at the ends of [ramp], in dB of (µm/s)²/Hz.
  ///
  /// Fixed and 100 dB apart, as in Swarm, so that a colour means the same at any
  /// time and at every station. They are set by what the stations send: at rest
  /// the middle of their spectra lies between -58 dB, on rock in the mountains,
  /// and -8 dB, in the middle of Kaohsiung, which is navy to cyan, and it takes
  /// shaking that people nearby feel to reach red.
  static const ({double low, double high}) levels = (low: -40, high: 60);

  /// The same for a station's dot, in dB above what is usual there.
  ///
  /// Not [levels]: at rest the stations are 45 dB apart, so by those a dot in a
  /// city would always look busier than one in the mountains in an earthquake
  /// too small to be felt. At rest the strongest moment of a minute is 3 to 11
  /// dB above the usual wherever the station is; 50 is 300 times the motion.
  static const ({double low, double high}) excess = (low: 10, high: 50);

  /// The outline of a dot without data.
  static Color get noData => const Color(0xFF9E9E9E).vision;
}
