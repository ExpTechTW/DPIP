import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The width of the widest of [labels] in [style], without a line break.
double widestEarthquakeShareLabel(
  BuildContext context,
  TextStyle style,
  Iterable<String> labels,
) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  try {
    var widest = 0.0;
    for (final label in labels) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout();
      widest = math.max(widest, painter.width);
    }
    return widest.ceilToDouble();
  } finally {
    painter.dispose();
  }
}
