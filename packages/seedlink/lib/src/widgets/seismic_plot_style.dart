import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The colours and text of both plots. The package has no theme of its own.
@immutable
final class SeismicPlotStyle {
  const SeismicPlotStyle({
    required this.surface,
    required this.trace,
    required this.grid,
    required this.label,
    required this.ramp,
  });

  /// What the plots are drawn on; they do not paint it themselves. It backs the
  /// labels that lie on the spectrogram.
  final Color surface;

  /// The waveform's line.
  final Color trace;

  /// Gridlines and the zero line.
  final Color grid;

  /// Axis labels.
  final TextStyle label;

  /// The spectrogram's colours from lowest to highest power, at least two, at
  /// equal distances. Where there is no data it shows [surface] instead, so none
  /// of them should be mistaken for that.
  final List<Color> ramp;

  @override
  bool operator ==(Object other) =>
      other is SeismicPlotStyle &&
      other.surface == surface &&
      other.trace == trace &&
      other.grid == grid &&
      other.label == label &&
      listEquals(other.ramp, ramp);

  @override
  int get hashCode =>
      Object.hash(surface, trace, grid, label, Object.hashAll(ramp));
}
