/// The colours of the tsunami wave bands, and the legend that keys them.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';

/// The legacy palette, kept because CWA's own bands did not change: over 3 m
/// is the alert colour, under 30 cm the quiet one. Getters rather than
/// `static const` because the colour-vision transform is not a compile-time
/// constant; the legend's swatches convert these same strings, so key and map
/// cannot drift.
abstract final class TsunamiBandPalette {
  static String get over3m => '#E543FF'.vision;
  static String get from1m => '#C90000'.vision;
  static String get from30cm => '#FFC900'.vision;
  static String get under30cm => '#00AAFF'.vision;

  /// A reading the height text would not parse. Neutral on purpose: it is not a
  /// band, and painting it the quiet blue would state a wave height CWA never
  /// reported.
  static String get unknown => '#9E9E9E'.vision;

  /// The band palette, for the map and the sheet's chips.
  static String of(TsunamiWaveBand band) => switch (band) {
    TsunamiWaveBand.over3m => over3m,
    TsunamiWaveBand.from1m => from1m,
    TsunamiWaveBand.from30cm => from30cm,
    TsunamiWaveBand.under30cm => under30cm,
  };
}

/// The height scale, plus the epicentre mark.
///
/// The four rows are the point of the layer: without them the colours on the
/// map are decoration. The epicentre keeps a row because a cross is not
/// obviously an earthquake to somebody who has never seen one.
Widget buildTsunamiLegend(AppLocalizations l10n) => MapLegendCard(
  child: SymbolLegend(
    items: [
      SymbolLegendItem(
        swatch: LegendDot(color: const Color(0xFFE543FF).vision),
        label: l10n.tsunamiBandOver3m,
      ),
      SymbolLegendItem(
        swatch: LegendDot(color: const Color(0xFFC90000).vision),
        label: l10n.tsunamiBand1To3m,
      ),
      SymbolLegendItem(
        swatch: LegendDot(color: const Color(0xFFFFC900).vision),
        label: l10n.tsunamiBand30cmTo1m,
      ),
      SymbolLegendItem(
        swatch: LegendDot(color: const Color(0xFF00AAFF).vision),
        label: l10n.tsunamiBandUnder30cm,
      ),
      SymbolLegendItem(
        swatch: Icon(
          Icons.close,
          size: 13,
          // The epicentre artwork's own red (`IntensityIconRenderer`), so
          // the key names the mark that is actually on the map.
          color: const Color(0xFFFF0000),
        ),
        label: l10n.tsunamiLegendEpicenter,
      ),
    ],
  ),
);
