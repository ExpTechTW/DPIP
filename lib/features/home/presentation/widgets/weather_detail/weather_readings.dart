import 'dart:math' as math;

/// What the weather service's raw readings mean: the dew point, the bearing
/// behind a wind direction label, the pressure expected at an altitude, and a
/// sensor text without the "no reading" markers.
abstract final class HomeWeatherReadings {
  /// Magnus–Tetens dew point in °C for [temperatureC] and [humidityPercent]
  /// (`1..100`), or null when either input is missing / non-positive.
  static double? dewPointCelsius(double? temperatureC, int? humidityPercent) {
    if (temperatureC == null ||
        humidityPercent == null ||
        humidityPercent <= 0) {
      return null;
    }
    const a = 17.625;
    const b = 243.04;
    final rh = humidityPercent.clamp(1, 100) / 100.0;
    final gamma = math.log(rh) + (a * temperatureC) / (b + temperatureC);
    final denom = a - gamma;
    if (denom.abs() < 1e-6) return null;
    return (b * gamma) / denom;
  }

  /// Parses an observed or forecast wind direction label into a compass
  /// bearing in degrees (`0 = N, 90 = E, 180 = S, 270 = W`), or null when
  /// unknown / calm.
  static double? parseWindBearingDegrees(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '-' || trimmed == '—') return null;

    // Numeric degree form (e.g. "225" or "225°").
    final numeric = double.tryParse(trimmed.replaceAll('°', '').trim());
    if (numeric != null && numeric.isFinite) {
      return ((numeric % 360) + 360) % 360;
    }

    final upper = trimmed.toUpperCase();
    final english = _englishCompass[upper];
    if (english != null) return english;

    // CWA Chinese wind-direction labels (e.g. "南南西", "偏東風", "東北").
    final normalised = trimmed
        // l10n-ignore: CWA wind-direction token parser, not display text
        .replaceAll('偏', '')
        // l10n-ignore: CWA wind-direction token parser, not display text
        .replaceAll('風', '')
        // l10n-ignore: CWA wind-direction token parser, not display text
        .replaceAll('风', '')
        // l10n-ignore: CWA wind-direction token parser, not display text
        .replaceAll('东', '東')
        .trim();
    return _chineseCompass[normalised];
  }

  static const Map<String, double> _englishCompass = {
    'N': 0,
    'NNE': 22.5,
    'NE': 45,
    'ENE': 67.5,
    'E': 90,
    'ESE': 112.5,
    'SE': 135,
    'SSE': 157.5,
    'S': 180,
    'SSW': 202.5,
    'SW': 225,
    'WSW': 247.5,
    'W': 270,
    'WNW': 292.5,
    'NW': 315,
    'NNW': 337.5,
  };

  static const Map<String, double> _chineseCompass = {
    // l10n-ignore: CWA wind-direction token parser, not display text
    '北': 0,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '北北東': 22.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '東北': 45,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '東北東': 67.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '東': 90,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '東南東': 112.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '東南': 135,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '南南東': 157.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '南': 180,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '南南西': 202.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '西南': 225,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '西南西': 247.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '西': 270,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '西北西': 292.5,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '西北': 315,
    // l10n-ignore: CWA wind-direction token parser, not display text
    '北北西': 337.5,
  };

  /// International Standard Atmosphere (ISA) reference barometric pressure
  /// (hPa) at [altitudeMetres] above sea level (`0..5000 m`), so high-altitude
  /// stations (e.g. Alishan 2413 m ≈ 755 hPa, Yushan 3845 m ≈ 629 hPa) centre
  /// their pressure gauge cleanly around local standard pressure.
  static double standardPressureHpa(double altitudeMetres) {
    final h = altitudeMetres.clamp(0.0, 5000.0);
    return 1013.25 * math.pow(1.0 - (0.0065 * h) / 288.15, 5.25588).toDouble();
  }

  /// Strips CWA missing/fault sentinel strings (`"-"`, `"無觀測"`, `"儀器故障"`)
  /// so absent automatic-station sensors fall back cleanly to dashes.
  static String? cleanSensorText(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed == '-' ||
        trimmed == '—' ||
        trimmed.toUpperCase() == 'N/A' ||
        // l10n-ignore: CWA API missing-observation sentinel, not display text
        trimmed == '無觀測' ||
        // l10n-ignore: CWA API faulty-sensor sentinel, not display text
        trimmed == '儀器故障') {
      return null;
    }
    return trimmed;
  }
}
