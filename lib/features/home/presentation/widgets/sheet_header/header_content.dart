/// What the home header shows, resolved once and drawn by either of its two
/// layouts.
library;

import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The area, its reading and the ink of the home header, ready to be laid out.
class HomeHeaderContent {
  const HomeHeaderContent({
    required this.areaName,
    required this.nationwide,
    required this.currentUnavailable,
    required this.manualLocation,
    required this.realtime,
    required this.conditionIcon,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.nameStyle,
    required this.tempStyle,
    required this.unitStyle,
    required this.shadows,
  });

  final String areaName;

  /// 全國: no township weather, the name only.
  final bool nationwide;

  /// 所在地 with no township resolved (GPS off, or outside Taiwan).
  final bool currentUnavailable;

  /// 所在地 pinned to a township by hand.
  final bool manualLocation;

  /// The selected area's own reading, or null while there is none.
  final WeatherRealtime? realtime;

  final IconData conditionIcon;

  /// The header's ink — the condition icon's too.
  ///
  /// Not the accent `weatherVisual` gives with the icon — that is a fixed
  /// [ColorScheme] role (amber for clear, grey for cloudy, …), chosen for the
  /// icon on its own without knowing what backdrop it will sit on. This icon
  /// sits directly on the weather sky next to the temperature, so it has to
  /// shift with it exactly as the rest of the ink does — a fixed dark accent is
  /// invisible against a night sky's white ink, and a fixed light accent is
  /// invisible against a clear noon sky's dark ink, whichever the semantic
  /// colour happened to pick.
  final Color foreground;
  final Color secondary;

  /// The small icons of the expanded header's inline stats.
  final Color accent;

  final TextStyle? nameStyle;
  final TextStyle? tempStyle;
  final TextStyle? unitStyle;

  /// The soft shadow under the expanded header's ink, or null for none.
  final List<Shadow>? shadows;

  // A missing reading is a dash, never a fabricated 0.0 — "no rain" and "no
  // data" must not match.
  String get temperatureText =>
      realtime?.data.temperature?.toStringAsFixed(1) ?? '—';

  String get rainText {
    final rain = realtime?.data.rain;
    return rain == null ? '—' : '${rain.toStringAsFixed(1)} mm';
  }

  String get humidityText {
    final humidity = realtime?.data.humidity;
    return humidity == null ? '—' : '$humidity%';
  }

  /// The station of [reading] and the time it was taken, in Taipei.
  static String observationLine(
    AppLocalizations l10n,
    WeatherRealtime reading,
  ) => l10n.weatherDataTime(
    reading.station.name,
    clockFormat.format(
      AppTime.taipei(
        DateTime.fromMillisecondsSinceEpoch(reading.time * 1000, isUtc: true),
      ),
    ),
  );
}
