/// What the station sheet shows and where it gets it from: the contract a
/// station-value layer implements, and the series its trend chart plots.
library;

import 'package:dpip/core/error/result.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A trend series to plot: absolute Unix-second [times] aligned index-wise to
/// [values] (nullable — a gap is skipped in the line).
///
/// [directions] is set only for the wind layer (meteorological ° from which
/// the wind blows); the chart then draws direction ticks on the speed curve.
class TrendSeries {
  const TrendSeries({
    required this.times,
    required this.values,
    this.directions,
  });

  final List<int> times;
  final List<double?> values;

  /// Wind direction (°) per sample, index-aligned to [times], or null when the
  /// layer has no direction channel.
  final List<int?>? directions;
}

/// What the station sheet needs from a station-value layer; the layer implements it.
abstract interface class StationSheetSource {
  /// The selected station code, or null when none is tapped.
  ValueListenable<String?> get selection;

  /// Bumped on every tap that (re-)selects a station, so the sheet can re-pop
  /// even when the same station is tapped again after being collapsed.
  ValueListenable<int> get selectionRevision;

  /// The station's display name for [id].
  String stationName(String id);

  /// A subtitle (county · town) for [id], or null.
  String? stationSubtitle(String id);

  /// The current reading text for [id] (e.g. "27.8°C"), or null if unknown.
  String? reading(String id);

  /// An icon rendered beside [reading] (e.g. a rotated wind arrow tinted by the
  /// station's current speed), or null for layers without one.
  Widget? readingIcon(String id);

  /// The colour this station's value has on the map, or null when it has no
  /// reading. Shown as a small mark beside the name so the sheet is visibly the
  /// dot the user just tapped — identity carried by a mark, not by tinting text.
  Color? valueColor(String id);

  /// The layer's short title (e.g. "溫度"), for the sheet header.
  String title(BuildContext context);

  /// The value unit (e.g. "°C"), labelling the chart's Y axis.
  String get unit;

  /// Fixed Y-axis floor for the trend chart, or null to auto-fit the series.
  double? get chartMinY;

  /// Fixed Y-axis ceiling for the trend chart, or null to auto-fit the series.
  double? get chartMaxY;

  /// When true, the trend plot is a bar chart (rain accumulation); otherwise a
  /// line (temperature / humidity / …).
  bool get chartBars;

  /// The trend series for [id] over [range] (`24h` | `7d`).
  Future<Result<TrendSeries>> trend(String id, String range);

  /// Programmatically select [id] and bump [selectionRevision] so the sheet
  /// opens (e.g. a ranking-list handoff). No-op when the id is unknown after
  /// data has loaded; callers should wait for the layer's [render] first.
  void select(String id);

  /// Deselects — collapses the sheet fully.
  void close();
}
