/// Expanded Page 2 telemetry Bento dashboard for the Home weather sheet.
///
/// Surfaces every live sensor reading from [WeatherRealtime], 24-hour
/// aggregates from [WeatherForecast], and offline astronomical ephemerides
/// ([SunEvents], [MoonPhase], [MoonRiseSet], [LunisolarCalendar], [SolarTerms],
/// and [TidalForcing]) in a dense, sky-adaptive Bento grid.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/astro/lunisolar_calendar.dart';
import 'package:dpip/core/astro/moon_phase.dart';
import 'package:dpip/core/astro/moon_rise_set.dart';
import 'package:dpip/core/astro/sky_position.dart';
import 'package:dpip/core/astro/solar_terms.dart';
import 'package:dpip/core/astro/sun_events.dart';
import 'package:dpip/core/astro/tidal_forcing.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/features/weather/domain/weather_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Dense Page 2 Bento dashboard rendered below the Home sheet's hero and
/// active-events cards when expanded on a township.
///
/// Zero extra network requests: every tile reads either in-memory data already
/// held by [HomeWeatherController] or offline ephemeris math memoised per
/// Taipei day / minute so scrolling never recomputes astronomy.
class HomeWeatherDetailGrid extends StatefulWidget {
  const HomeWeatherDetailGrid({
    super.key,
    this.reveal = 0,
    this.sky,
    this.weatherMode = WeatherMode.auto,
  });

  /// Weather-backdrop reveal (`0..1`), matching [HomeForecastSection].
  final double reveal;

  /// Live sky tint (`SkyLutCache.cardAmbient`), or null before the first bake.
  final Color? sky;

  /// Active backdrop weather mode for sky-adaptive accent selection.
  final WeatherMode weatherMode;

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

  @override
  State<HomeWeatherDetailGrid> createState() => _HomeWeatherDetailGridState();
}

class _HomeWeatherDetailGridState extends State<HomeWeatherDetailGrid> {
  static const int _inkSteps = 8;
  static const double _standardPressureHpa = 1013.25;
  static const double _bentoGutter = AppSpacing.sm + 2;
  static const double _rowGap = AppSpacing.md;
  static final DateFormat _clockFmt = DateFormat('HH:mm');
  static final DateFormat _monthDayFmt = DateFormat('MM/dd');
  static final NumberFormat _intFmt = NumberFormat('#,##0');

  WeatherForecast? _cachedForecast;
  int? _forecastHour;
  _ForecastSummary? _forecastSummary;

  WeatherTrend? _cachedTrend;
  _TrendSummary? _trendSummary;

  (int dayKey, int latKey, int lngKey)? _dailyAstroKey;
  _DailyAstroBundle? _dailyAstro;

  /// The last [_PlaceDayAstro] solved, shared by every mount of the grid.
  ///
  /// The grid is unmounted whenever the sheet leaves the top, which drops
  /// [_dailyAstro] with it. Solving the same day again for the same place would
  /// land on the very frame the sheet finishes opening.
  static _PlaceDayAstro? _placeDayAstro;

  (int utcMinute, int latKey, int lngKey)? _minuteAstroKey;
  _MinuteAstroSnapshot? _minuteAstro;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reveal = widget.reveal;
    final inkReveal = (reveal * _inkSteps).round() / _inkSteps;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      inkReveal: inkReveal,
      sky: widget.sky,
      weatherMode: widget.weatherMode,
    );

    final (
      :areaCode,
      :weatherCode,
      :weather,
      :stationTrendCode,
      :stationTrend,
      :forecast,
    ) = context
        .select<
          HomeWeatherController,
          ({
            String? areaCode,
            String? weatherCode,
            WeatherRealtime? weather,
            String? stationTrendCode,
            WeatherTrend? stationTrend,
            WeatherForecast? forecast,
          })
        >(
          (c) => (
            areaCode: c.areaCode,
            weatherCode: c.weatherCode,
            weather: c.weather,
            stationTrendCode: c.stationTrendCode,
            stationTrend: c.stationTrend,
            forecast: c.forecast,
          ),
        );

    final realtime = weatherCode == areaCode ? weather : null;
    final trend = stationTrendCode == areaCode ? stationTrend : null;
    final data = realtime?.data;
    final directory = context.read<TownDirectory>();
    final town = areaCode == null ? null : directory.byCode(areaCode);

    final lat = realtime?.station.latitude ?? town?.lat;
    final lng = realtime?.station.longitude ?? town?.lng;

    final utcNow = AppTime.utc;
    final summary = _summarizeForecast(forecast, AppTime.taipei(utcNow).hour);
    final trendSummary = _summarizeTrend(trend);
    // `/weather/realtime` only carries sea-level pressure on low-elevation
    // synoptic (`46*`) stations; automatic and mountain stations supply their
    // real barometric pressure through `/weather/trend/:id`.
    final realtimePressure = data?.pressure;
    final pressure = realtimePressure ?? trendSummary?.latestPressure;
    final referencePressureHpa = realtimePressure != null
        ? _standardPressureHpa
        : HomeWeatherDetailGrid.standardPressureHpa(
            realtime?.station.altitude ?? 0,
          );
    final dailyAstro = lat != null && lng != null
        ? _resolveDailyAstro(utcNow, lat, lng)
        : null;
    final minuteAstro = lat != null && lng != null
        ? _resolveMinuteAstro(utcNow, lat, lng)
        : null;

    // Collapse 2-column Bento rows into 1 column only on very narrow screens
    // paired with large accessibility text scaling so no card ever clips.
    final media = MediaQuery.of(context);
    final effectiveWidth = media.size.width / media.textScaler.scale(1);
    final singleColumn = effectiveWidth < 250;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: Wind & Gust Compass + Humidity / Dew Point / Feels-Like.
        _BentoRow(
          singleColumn: singleColumn,
          gutter: _bentoGutter,
          left: _WindCard(
            data: data,
            summary: summary,
            trendSummary: trendSummary,
            palette: palette,
            l10n: l10n,
          ),
          right: _HumidityDewCard(
            data: data,
            summary: summary,
            palette: palette,
            l10n: l10n,
          ),
        ),
        const SizedBox(height: _rowGap),

        // Row 2: Barometric Pressure Arc Gauge + Visibility / Sunshine / Range.
        _BentoRow(
          singleColumn: singleColumn,
          gutter: _bentoGutter,
          left: _PressureCard(
            pressure: pressure,
            referenceHpa: referencePressureHpa,
            trendSummary: trendSummary,
            palette: palette,
            l10n: l10n,
          ),
          right: _VisibilitySunshineCard(
            data: data,
            summary: summary,
            palette: palette,
            l10n: l10n,
          ),
        ),

        // Row 3: 24-Hour Rain Probability & Humidity Profile (when forecast exists).
        if (forecast != null &&
            forecast.forecast.isNotEmpty &&
            summary != null) ...[
          const SizedBox(height: _rowGap),
          _RainWindProfileCard(
            points: forecast.forecast,
            summary: summary,
            palette: palette,
            l10n: l10n,
          ),
        ],

        // Row 4: Full-width Solar Trajectory, Twilight, Golden/Blue Hour & Almanac.
        if (dailyAstro != null && minuteAstro != null) ...[
          const SizedBox(height: _rowGap),
          _SolarCard(
            daily: dailyAstro,
            live: minuteAstro,
            palette: palette,
            l10n: l10n,
            clockFmt: _clockFmt,
            monthDayFmt: _monthDayFmt,
          ),
          const SizedBox(height: _rowGap),

          // Row 5: Moon Phase & Rise/Set + Astronomical Tidal Forcing.
          _BentoRow(
            singleColumn: singleColumn,
            gutter: _bentoGutter,
            left: _MoonCard(
              daily: dailyAstro,
              live: minuteAstro,
              palette: palette,
              l10n: l10n,
              clockFmt: _clockFmt,
              monthDayFmt: _monthDayFmt,
              intFmt: _intFmt,
            ),
            right: _TideCard(
              daily: dailyAstro,
              live: minuteAstro,
              palette: palette,
              l10n: l10n,
              clockFmt: _clockFmt,
            ),
          ),
        ],

        // Row 6: Full-width Nearest Weather Station Telemetry & Map Handoff.
        if (realtime != null) ...[
          const SizedBox(height: _rowGap),
          _StationTelemetryCard(
            realtime: realtime,
            forecast: forecast,
            palette: palette,
            l10n: l10n,
            clockFmt: _clockFmt,
          ),
        ],
      ],
    );
  }

  _ForecastSummary? _summarizeForecast(WeatherForecast? forecast, int hour) {
    if (forecast == null || forecast.forecast.isEmpty) return null;
    if (identical(_cachedForecast, forecast) &&
        _forecastHour == hour &&
        _forecastSummary != null) {
      return _forecastSummary;
    }
    final points = forecast.forecast;
    var minTemp = points.first.temperature;
    var maxTemp = minTemp;
    var minApparent = points.first.apparentTemp;
    var maxApparent = minApparent;
    var minHumidity = points.first.humidity;
    var maxHumidity = minHumidity;
    var sumHumidity = 0;
    var maxPop = points.first.pop;
    var peakPopTime = points.first.time;
    var peakWind = points.first.wind;
    var peakWindTime = points.first.time;

    for (final p in points) {
      if (p.temperature < minTemp) minTemp = p.temperature;
      if (p.temperature > maxTemp) maxTemp = p.temperature;
      if (p.apparentTemp < minApparent) minApparent = p.apparentTemp;
      if (p.apparentTemp > maxApparent) maxApparent = p.apparentTemp;
      if (p.humidity < minHumidity) minHumidity = p.humidity;
      if (p.humidity > maxHumidity) maxHumidity = p.humidity;
      sumHumidity += p.humidity;
      if (p.pop > maxPop) {
        maxPop = p.pop;
        peakPopTime = p.time;
      }
      if (p.wind.speed > peakWind.speed ||
          (p.wind.speed == peakWind.speed &&
              p.wind.beaufort > peakWind.beaufort)) {
        peakWind = p.wind;
        peakWindTime = p.time;
      }
    }
    // A five-minute reuse window can straddle a Taipei hour boundary.
    // The wire labels have no dates. Advance only across an explicit pair
    // of adjacent hours, without inferring times for missing points.
    String label(int h) => '${h.toString().padLeft(2, '0')}:00';
    final advanced =
        points.length > 1 &&
        points.first.time == label((hour + 23) % 24) &&
        points[1].time == label(hour);
    final summary = _ForecastSummary(
      current: advanced ? points[1] : points.first,
      minTemp: minTemp,
      maxTemp: maxTemp,
      minApparent: minApparent,
      maxApparent: maxApparent,
      minHumidity: minHumidity,
      maxHumidity: maxHumidity,
      avgHumidity: (sumHumidity / points.length).round(),
      maxPop: maxPop,
      peakPopTime: peakPopTime,
      peakWind: peakWind,
      peakWindTime: peakWindTime,
    );
    _cachedForecast = forecast;
    _forecastHour = hour;
    _forecastSummary = summary;
    return summary;
  }

  _TrendSummary? _summarizeTrend(WeatherTrend? trend) {
    if (trend == null) return null;
    if (identical(_cachedTrend, trend) && _trendSummary != null) {
      return _trendSummary;
    }

    int? latestPresIdx;
    double? minPres;
    double? maxPres;
    for (var i = 0; i < trend.pressure.length; i++) {
      final p = trend.pressure[i];
      if (p == null) continue;
      latestPresIdx = i;
      if (minPres == null || p < minPres) minPres = p;
      if (maxPres == null || p > maxPres) maxPres = p;
    }

    double? delta3h;
    if (latestPresIdx != null && latestPresIdx < trend.times.length) {
      final latestTime = trend.times[latestPresIdx];
      final latestPres = trend.pressure[latestPresIdx]!;
      const targetGap = 3 * 3600;
      int? bestIdx;
      var bestError = 1 << 30;
      for (var i = latestPresIdx - 1; i >= 0; i--) {
        if (i >= trend.times.length || trend.pressure[i] == null) continue;
        final gap = latestTime - trend.times[i];
        if (gap < 2 * 3600 || gap > 5 * 3600) continue;
        final err = (gap - targetGap).abs();
        if (err < bestError) {
          bestError = err;
          bestIdx = i;
        }
      }
      if (bestIdx != null) {
        delta3h = latestPres - trend.pressure[bestIdx]!;
      }
    }

    // Exact 1° observed wind bearing from the latest non-calm sample.
    double? latestWindBearing;
    for (var i = trend.windDirection.length - 1; i >= 0; i--) {
      final dir = trend.windDirection[i];
      final spd = i < trend.windSpeed.length ? trend.windSpeed[i] : null;
      if (dir == null) continue;
      if (spd != null && spd <= 0 && dir == 0) continue;
      latestWindBearing = ((dir % 360) + 360) % 360.0;
      break;
    }

    final summary = _TrendSummary(
      latestPressure: latestPresIdx == null
          ? null
          : trend.pressure[latestPresIdx],
      pressureDelta3h: delta3h,
      minPressure24h: minPres,
      maxPressure24h: maxPres,
      latestWindBearingDegrees: latestWindBearing,
    );
    _cachedTrend = trend;
    _trendSummary = summary;
    return summary;
  }

  _DailyAstroBundle _resolveDailyAstro(
    DateTime utcNow,
    double lat,
    double lng,
  ) {
    final taipeiNow = AppTime.taipei(utcNow);
    final dayKey =
        taipeiNow.year * 10000 + taipeiNow.month * 100 + taipeiNow.day;
    final latKey = (lat * 100).round();
    final lngKey = (lng * 100).round();
    final key = (dayKey, latKey, lngKey);
    if (_dailyAstroKey == key && _dailyAstro != null) return _dailyAstro!;

    final dayStartUtc = DateTime.utc(
      taipeiNow.year,
      taipeiNow.month,
      taipeiNow.day,
    ).subtract(const Duration(hours: 8));

    var day = _placeDayAstro;
    if (day == null ||
        day.dayStartUtc != dayStartUtc ||
        day.lat != lat ||
        day.lng != lng) {
      _placeDayAstro = day = _solvePlaceDay(dayStartUtc, lat, lng);
    }
    // Not part of the day: the next term changes at an instant inside one.
    final (nextTerm, nextTermAt) = SolarTerms.upcoming(utcNow);

    final bundle = _DailyAstroBundle(
      day: day,
      nextSolarTerm: nextTerm,
      nextSolarTermAt: nextTermAt,
    );
    _dailyAstroKey = key;
    _dailyAstro = bundle;
    return bundle;
  }

  static _PlaceDayAstro _solvePlaceDay(
    DateTime dayStartUtc,
    double lat,
    double lng,
  ) => (
    dayStartUtc: dayStartUtc,
    lat: lat,
    lng: lng,
    sunEvents: SunEvents.of(dayStartUtc, latitude: lat, longitude: lng),
    sunAltitudesDeg: List<double>.generate(25, (hour) {
      final at = dayStartUtc.add(Duration(hours: hour));
      return SunEvents.lookFrom(at, latitude: lat, longitude: lng).altitude *
          180 /
          math.pi;
    }, growable: false),
    moonRiseSet: MoonRiseSet.of(dayStartUtc, latitude: lat, longitude: lng),
    nextFullMoon: MoonPhase.nextFullMoon(dayStartUtc),
    lunarDate: LunisolarCalendar.of(dayStartUtc),
    tideExtremes: TidalForcing.extremes(
      dayStartUtc,
      latitude: lat,
      longitude: lng,
    ),
    tideCurveMetres: List<double>.generate(25, (hour) {
      final at = dayStartUtc.add(Duration(hours: hour));
      return TidalForcing.at(
        at,
        latitude: lat,
        longitude: lng,
      ).equilibriumMetres;
    }, growable: false),
  );

  _MinuteAstroSnapshot _resolveMinuteAstro(
    DateTime utcNow,
    double lat,
    double lng,
  ) {
    final minute =
        utcNow.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    final latKey = (lat * 100).round();
    final lngKey = (lng * 100).round();
    final key = (minute, latKey, lngKey);
    if (_minuteAstroKey == key && _minuteAstro != null) return _minuteAstro!;

    final taipei = AppTime.taipei(utcNow);
    final hourFraction = taipei.hour + taipei.minute / 60.0;
    final sunLook = SunEvents.lookFrom(utcNow, latitude: lat, longitude: lng);
    final moonPhase = MoonPhase.at(utcNow);
    final moonAbove = MoonRiseSet.aboveHorizon(
      utcNow,
      latitude: lat,
      longitude: lng,
    );
    final tideNow = TidalForcing.at(utcNow, latitude: lat, longitude: lng);

    final snapshot = _MinuteAstroSnapshot(
      taipeiHourFraction: hourFraction,
      sunLook: sunLook,
      moonPhase: moonPhase,
      moonAboveHorizon: moonAbove,
      tideNow: tideNow,
    );
    _minuteAstroKey = key;
    _minuteAstro = snapshot;
    return snapshot;
  }
}

class _ForecastSummary {
  const _ForecastSummary({
    required this.current,
    required this.minTemp,
    required this.maxTemp,
    required this.minApparent,
    required this.maxApparent,
    required this.minHumidity,
    required this.maxHumidity,
    required this.avgHumidity,
    required this.maxPop,
    required this.peakPopTime,
    required this.peakWind,
    required this.peakWindTime,
  });

  final WeatherForecastPoint current;
  final double minTemp;
  final double maxTemp;
  final double minApparent;
  final double maxApparent;
  final int minHumidity;
  final int maxHumidity;
  final int avgHumidity;
  final int maxPop;
  final String peakPopTime;
  final ForecastWind peakWind;
  final String peakWindTime;
}

class _TrendSummary {
  const _TrendSummary({
    required this.latestPressure,
    required this.pressureDelta3h,
    required this.minPressure24h,
    required this.maxPressure24h,
    required this.latestWindBearingDegrees,
  });

  final double? latestPressure;
  final double? pressureDelta3h;
  final double? minPressure24h;
  final double? maxPressure24h;
  final double? latestWindBearingDegrees;
}

/// What one Taipei day at one exact place decides on its own.
typedef _PlaceDayAstro = ({
  DateTime dayStartUtc,
  double lat,
  double lng,
  SunEvents sunEvents,
  List<double> sunAltitudesDeg,
  MoonRiseSet moonRiseSet,
  DateTime nextFullMoon,
  LunisolarDate lunarDate,
  List<TidalExtreme> tideExtremes,
  List<double> tideCurveMetres,
});

class _DailyAstroBundle {
  const _DailyAstroBundle({
    required this.day,
    required this.nextSolarTerm,
    required this.nextSolarTermAt,
  });

  final _PlaceDayAstro day;
  final SolarTerm nextSolarTerm;
  final DateTime nextSolarTermAt;
}

class _MinuteAstroSnapshot {
  const _MinuteAstroSnapshot({
    required this.taipeiHourFraction,
    required this.sunLook,
    required this.moonPhase,
    required this.moonAboveHorizon,
    required this.tideNow,
  });

  final double taipeiHourFraction;
  final Horizontal sunLook;
  final MoonPhase moonPhase;
  final bool moonAboveHorizon;
  final TidalForcing tideNow;
}

// ---------------------------------------------------------------------------
// Shared Bento layout primitives
// ---------------------------------------------------------------------------

class _BentoRow extends StatelessWidget {
  const _BentoRow({
    required this.singleColumn,
    required this.gutter,
    required this.left,
    required this.right,
  });

  final bool singleColumn;
  final double gutter;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    if (singleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          left,
          SizedBox(height: gutter),
          right,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          SizedBox(width: gutter),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _BentoCard extends StatelessWidget {
  const _BentoCard({
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md + 2),
  });

  final HomeWeatherPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: AppRadius.large,
        border: Border.all(color: palette.cardBorder, width: 0.8),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _CardTitleRow extends StatelessWidget {
  const _CardTitleRow({
    required this.icon,
    required this.title,
    required this.palette,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final HomeWeatherPalette palette;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: palette.accent),
        const SizedBox(width: AppSpacing.xs + 2),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              color: palette.secondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing case final widget?) ...[
          const SizedBox(width: AppSpacing.xs),
          // Aligned within its slot, not just text-aligned: the Flexible's
          // slot is half the row, and a widget left at its start sat mid-card
          // instead of against the edge.
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: widget,
            ),
          ),
        ],
      ],
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    required this.palette,
    this.highlight = false,
  });

  final String label;
  final String value;
  final HomeWeatherPalette palette;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.secondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          flex: 3,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: highlight ? palette.accent : palette.foreground,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 0.8,
    margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
    color: color,
  );
}

// ---------------------------------------------------------------------------
// Card 1: Wind & Gust Compass
// ---------------------------------------------------------------------------

class _WindCard extends StatelessWidget {
  const _WindCard({
    required this.data,
    required this.summary,
    required this.trendSummary,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtimeData? data;
  final _ForecastSummary? summary;
  final _TrendSummary? trendSummary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wind = data?.wind;
    final gust = data?.gust;
    final rawDirection =
        HomeWeatherDetailGrid.cleanSensorText(wind?.direction) ??
        HomeWeatherDetailGrid.cleanSensorText(summary?.current.wind.direction);
    final speed = wind?.speed ?? summary?.current.wind.speed;
    final beaufort = wind?.beaufort ?? summary?.current.wind.beaufort;
    // Prefer the station's exact 1° wind bearing from `/weather/trend/:id`
    // when wind is blowing; fall back to parsing the compass text label.
    final parsedBearing = HomeWeatherDetailGrid.parseWindBearingDegrees(
      rawDirection,
    );
    final bearing = (speed != null && speed > 0)
        ? (trendSummary?.latestWindBearingDegrees ?? parsedBearing)
        : parsedBearing;

    final dirLabel = rawDirection != null && beaufort != null
        ? l10n.homeForecastWind(rawDirection, beaufort.toString())
        : rawDirection ??
              (beaufort != null
                  ? l10n.homeDetailBeaufort(beaufort.toString())
                  : '—');

    final gustValue = gust?.speed != null
        ? '${gust!.speed!.toStringAsFixed(1)} m/s'
        : gust?.beaufort != null
        ? l10n.homeDetailBeaufort(gust!.beaufort!.toString())
        : '—';

    final peakWind = summary?.peakWind;
    final peakLabel = peakWind == null
        ? '—'
        : '${peakWind.speed.toStringAsFixed(1)} m/s';

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.air_outlined,
            title: l10n.weatherRankingWind,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: SizedBox.square(
              dimension: 84,
              child: CustomPaint(
                painter: _WindCompassPainter(
                  bearingDegrees: bearing,
                  foreground: palette.foreground,
                  secondary: palette.secondary,
                  accent: palette.accent,
                  ringColor: palette.divider,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            speed == null ? '—' : speed.toStringAsFixed(1),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: palette.foreground,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            'm/s',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: palette.secondary,
                              fontSize: 9.5,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            dirLabel,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          _Hairline(color: palette.divider),
          _MetricLine(
            label: l10n.eventFactGust,
            value: gustValue,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.trendRange24h,
            value: peakLabel,
            palette: palette,
          ),
        ],
      ),
    );
  }
}

class _WindCompassPainter extends CustomPainter {
  const _WindCompassPainter({
    required this.bearingDegrees,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.ringColor,
  });

  final double? bearingDegrees;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;

    // Outer subtle ring.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 24 compass ticks.
    final tickPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.0;
    for (var i = 0; i < 24; i++) {
      final angle = (i * 15 - 90) * math.pi / 180;
      final isCardinal = i % 6 == 0;
      final inner = radius - (isCardinal ? 6.5 : 3.5);
      tickPaint.color = isCardinal
          ? secondary.withValues(alpha: 0.72)
          : secondary.withValues(alpha: 0.28);
      tickPaint.strokeWidth = isCardinal ? 1.5 : 0.9;
      canvas.drawLine(
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        ),
        tickPaint,
      );
    }

    // North notch marker at 12 o'clock.
    final northTip = Offset(center.dx, center.dy - radius - 0.5);
    final northPath = Path()
      ..moveTo(northTip.dx, northTip.dy)
      ..lineTo(northTip.dx - 2.6, northTip.dy + 4.8)
      ..lineTo(northTip.dx + 2.6, northTip.dy + 4.8)
      ..close();
    canvas.drawPath(
      northPath,
      Paint()..color = secondary.withValues(alpha: 0.8),
    );

    if (bearingDegrees == null) return;
    final rad = (bearingDegrees! - 90) * math.pi / 180;
    final cosA = math.cos(rad);
    final sinA = math.sin(rad);
    final perpX = -sinA;
    final perpY = cosA;

    // Directional arrowhead on the perimeter pointing to the wind bearing.
    final tipR = radius - 1;
    final baseR = radius - 9.5;
    final arrow = Path()
      ..moveTo(center.dx + tipR * cosA, center.dy + tipR * sinA)
      ..lineTo(
        center.dx + baseR * cosA + 4.2 * perpX,
        center.dy + baseR * sinA + 4.2 * perpY,
      )
      ..lineTo(
        center.dx + baseR * cosA - 4.2 * perpX,
        center.dy + baseR * sinA - 4.2 * perpY,
      )
      ..close();
    canvas.drawPath(arrow, Paint()..color = accent);

    // Opposite tail dot.
    final tailR = radius - 4;
    canvas.drawCircle(
      Offset(center.dx - tailR * cosA, center.dy - tailR * sinA),
      2.3,
      Paint()..color = foreground.withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _WindCompassPainter old) =>
      old.bearingDegrees != bearingDegrees ||
      old.foreground != foreground ||
      old.secondary != secondary ||
      old.accent != accent ||
      old.ringColor != ringColor;
}

// ---------------------------------------------------------------------------
// Card 2: Humidity, Dew Point, Feels-Like & Rain Risk
// ---------------------------------------------------------------------------

class _HumidityDewCard extends StatelessWidget {
  const _HumidityDewCard({
    required this.data,
    required this.summary,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtimeData? data;
  final _ForecastSummary? summary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final humidity = data?.humidity ?? summary?.current.humidity;
    final temp = data?.temperature ?? summary?.current.temperature;
    final dewPoint = HomeWeatherDetailGrid.dewPointCelsius(temp, humidity);
    final apparent = summary?.current.apparentTemp;
    final rain = data?.rain;

    final fillFraction = humidity == null
        ? 0.0
        : (humidity.clamp(0, 100) / 100.0);

    final popText = summary == null
        ? '—'
        : '${summary!.maxPop}% · ${summary!.peakPopTime}';

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.water_drop_outlined,
            title: l10n.weatherHumidity,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              humidity == null ? '—' : '$humidity%',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w700,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: palette.cardInnerFill),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: fillFraction,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            palette.accent.withValues(alpha: 0.65),
                            palette.accent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _MetricLine(
            label: l10n.homeDetailDewPoint,
            value: dewPoint == null ? '—' : '${dewPoint.toStringAsFixed(1)}°C',
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.eventFactRainfall,
            value: rain == null ? '—' : '${rain.toStringAsFixed(1)} mm',
            palette: palette,
            highlight: (rain ?? 0) > 0,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.homeDetailRainChance,
            value: popText,
            palette: palette,
            highlight: (summary?.maxPop ?? 0) >= 50,
          ),
          if (apparent != null) ...[
            const SizedBox(height: AppSpacing.xs),
            _MetricLine(
              label: l10n.homeForecastFeelsLike(apparent.round().toString()),
              value:
                  '${summary!.minApparent.round()}°–${summary!.maxApparent.round()}°',
              palette: palette,
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Card 3: Barometric Pressure Arc Gauge
// ---------------------------------------------------------------------------

class _PressureCard extends StatelessWidget {
  const _PressureCard({
    required this.pressure,
    required this.referenceHpa,
    required this.trendSummary,
    required this.palette,
    required this.l10n,
  });

  final double? pressure;
  final double referenceHpa;
  final _TrendSummary? trendSummary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final delta3h = trendSummary?.pressureDelta3h;
    final String primaryLabel;
    final String primaryValue;
    if (delta3h != null) {
      primaryLabel = 'Δ 3h';
      primaryValue =
          '${delta3h >= 0 ? '+' : ''}${delta3h.toStringAsFixed(1)} hPa';
    } else if (pressure != null) {
      final delta = pressure! - referenceHpa;
      primaryLabel = 'Δ ${referenceHpa.round()}';
      primaryValue = '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} hPa';
    } else {
      primaryLabel = 'Δ ${referenceHpa.round()}';
      primaryValue = '—';
    }

    final minP = trendSummary?.minPressure24h;
    final maxP = trendSummary?.maxPressure24h;
    final range24h = minP != null && maxP != null
        ? '${minP.toStringAsFixed(0)}–${maxP.toStringAsFixed(0)}'
        : null;

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.speed_outlined,
            title: l10n.mapLayerPressure,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          SizedBox(
            height: 76,
            child: CustomPaint(
              painter: _PressureGaugePainter(
                pressure: pressure,
                referenceHpa: referenceHpa,
                trackColor: palette.cardInnerFill,
                tickColor: palette.secondary,
                accent: palette.accent,
                foreground: palette.foreground,
              ),
              child: Align(
                alignment: const Alignment(0, 0.55),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        pressure == null ? '—' : pressure!.toStringAsFixed(1),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: palette.foreground,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'hPa',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.secondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: primaryLabel,
            value: primaryValue,
            palette: palette,
          ),
          if (range24h != null) ...[
            const SizedBox(height: AppSpacing.xs),
            _MetricLine(
              label: l10n.trendRange24h,
              value: range24h,
              palette: palette,
            ),
          ],
        ],
      ),
    );
  }
}

class _PressureGaugePainter extends CustomPainter {
  const _PressureGaugePainter({
    required this.pressure,
    required this.referenceHpa,
    required this.trackColor,
    required this.tickColor,
    required this.accent,
    required this.foreground,
  });

  static const double _halfSpanHpa = 40;
  static const double _startAngle = 150 * math.pi / 180;
  static const double _sweepAngle = 240 * math.pi / 180;

  final double? pressure;
  final double referenceHpa;
  final Color trackColor;
  final Color tickColor;
  final Color accent;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    final minHpa = referenceHpa - _halfSpanHpa;
    final maxHpa = referenceHpa + _halfSpanHpa;
    final radius = math.min(size.width * 0.44, size.height * 0.62);
    final center = Offset(size.width / 2, size.height * 0.64);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background arc track.
    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Subtle scale ticks.
    final tickPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.35)
      ..strokeWidth = 1.0;
    for (var i = 0; i <= 8; i++) {
      final a = _startAngle + _sweepAngle * (i / 8);
      final rIn = radius - 8;
      final rOut = radius - 4.5;
      canvas.drawLine(
        Offset(center.dx + rIn * math.cos(a), center.dy + rIn * math.sin(a)),
        Offset(center.dx + rOut * math.cos(a), center.dy + rOut * math.sin(a)),
        tickPaint,
      );
    }

    // Standard atmospheric reference notch at 12 o'clock ([referenceHpa]).
    final stdA = _startAngle + _sweepAngle * 0.5;
    canvas.drawLine(
      Offset(
        center.dx + (radius - 6) * math.cos(stdA),
        center.dy + (radius - 6) * math.sin(stdA),
      ),
      Offset(
        center.dx + (radius + 4) * math.cos(stdA),
        center.dy + (radius + 4) * math.sin(stdA),
      ),
      Paint()
        ..color = tickColor.withValues(alpha: 0.75)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    if (pressure == null) return;
    final t = ((pressure! - minHpa) / (maxHpa - minHpa)).clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      _startAngle,
      _sweepAngle * t,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    final angle = _startAngle + _sweepAngle * t;
    final dot = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawCircle(dot, 5.2, Paint()..color = foreground);
    canvas.drawCircle(dot, 2.8, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _PressureGaugePainter old) =>
      old.pressure != pressure ||
      old.referenceHpa != referenceHpa ||
      old.trackColor != trackColor ||
      old.tickColor != tickColor ||
      old.accent != accent ||
      old.foreground != foreground;
}

// ---------------------------------------------------------------------------
// Card 4: Visibility, Sunshine & 24h Thermal/Humidity Range
// ---------------------------------------------------------------------------

class _VisibilitySunshineCard extends StatelessWidget {
  const _VisibilitySunshineCard({
    required this.data,
    required this.summary,
    required this.palette,
    required this.l10n,
  });

  final WeatherRealtimeData? data;
  final _ForecastSummary? summary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visibilityText = HomeWeatherDetailGrid.cleanSensorText(
      data?.visibilityText,
    );
    final visibilityLabel = data?.visibility != null
        ? '${data!.visibility!.toStringAsFixed(1)} km'
        : visibilityText ?? '—';

    final sunshineLabel = data?.sunshine != null
        ? '${data!.sunshine!.toStringAsFixed(1)} h'
        : '—';

    final diurnalRange = summary == null
        ? '—'
        : '${(summary!.maxTemp - summary!.minTemp).toStringAsFixed(1)}°C';

    final humidityRange = summary == null
        ? '—'
        : '${summary!.minHumidity}%–${summary!.maxHumidity}%';

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.visibility_outlined,
            title: l10n.eventFactVisibility,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              visibilityLabel,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w700,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _Hairline(color: palette.divider),
          _MetricLine(
            label: l10n.sunSectionDaylight,
            value: sunshineLabel,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.weatherRankingExtremeRange,
            value: diurnalRange,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.weatherHumidity,
            value: humidityRange,
            palette: palette,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Card 5 (Full Width): 24h Rain Probability & Humidity Overlay Profile
// ---------------------------------------------------------------------------

class _RainWindProfileCard extends StatelessWidget {
  const _RainWindProfileCard({
    required this.points,
    required this.summary,
    required this.palette,
    required this.l10n,
  });

  final List<WeatherForecastPoint> points;
  final _ForecastSummary summary;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tickIndices = {
      0,
      points.length ~/ 4,
      points.length ~/ 2,
      (points.length * 3) ~/ 4,
      points.length - 1,
    }.toList()..sort();

    return _BentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.umbrella_outlined,
            title: l10n.homeDetailRainChance,
            palette: palette,
            trailing: Text(
              l10n.homeDetailRainSummary(
                summary.maxPop.toString(),
                summary.avgHumidity.toString(),
              ),
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.secondary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // The chart draws two series on one box — rain chance as bars,
          // humidity as the line — and without a key the line read as rain.
          // A Wrap, so a narrow phone at a large text step folds the key onto
          // a second line instead of running it off the card.
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _ChartLegendItem(
                swatch: _LegendSwatch.bar,
                color: palette.accent,
                label: l10n.homeDetailRainChance,
                palette: palette,
              ),
              _ChartLegendItem(
                swatch: _LegendSwatch.line,
                color: palette.foreground.withValues(alpha: 0.72),
                label: l10n.weatherHumidity,
                palette: palette,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 68,
            child: CustomPaint(
              painter: _RainHumidityChartPainter(
                points: points,
                accent: palette.accent,
                lineColor: palette.foreground.withValues(alpha: 0.72),
                gridColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final idx in tickIndices)
                Flexible(
                  child: Text(
                    points[idx].time,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.secondary,
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
          _Hairline(color: palette.divider),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              // Each chip says what its number is: bare, "20% (00:00)" read as
              // a second copy of the title row and "17°–23°" as the air
              // temperature, when they are the rain peak's hour and the
              // feels-like range.
              _CompactStatChip(
                icon: Icons.water_drop_outlined,
                label: l10n.homeDetailRainPeakTime(summary.peakPopTime),
                palette: palette,
              ),
              _CompactStatChip(
                icon: Icons.air_outlined,
                label: l10n.homeDetailPeakWind(
                  '${l10n.homeForecastWind(summary.peakWind.direction, summary.peakWind.beaufort.toString())} · ${summary.peakWind.speed.toStringAsFixed(1)} m/s',
                ),
                palette: palette,
              ),
              _CompactStatChip(
                icon: Icons.thermostat_outlined,
                label: l10n.homeDetailFeelsLikeRange(
                  summary.minApparent.round().toString(),
                  summary.maxApparent.round().toString(),
                ),
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _LegendSwatch { bar, line }

/// One entry of a chart's key: a swatch drawn the way its series is (a short
/// bar, or a stroke) beside the series' name.
class _ChartLegendItem extends StatelessWidget {
  const _ChartLegendItem({
    required this.swatch,
    required this.color,
    required this.label,
    required this.palette,
  });

  final _LegendSwatch swatch;
  final Color color;
  final String label;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        switch (swatch) {
          _LegendSwatch.bar => Container(
            width: 6,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          _LegendSwatch.line => Container(
            width: 12,
            height: 2,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        },
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: palette.secondary, fontSize: 10),
        ),
      ],
    );
  }
}

class _RainHumidityChartPainter extends CustomPainter {
  const _RainHumidityChartPainter({
    required this.points,
    required this.accent,
    required this.lineColor,
    required this.gridColor,
  });

  final List<WeatherForecastPoint> points;
  final Color accent;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    // Subtle 50% and 100% horizontal reference lines.
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      gridPaint,
    );

    final count = points.length;
    final slotW = size.width / count;
    final barW = (slotW * 0.56).clamp(3.0, 12.0);

    // POP vertical bars.
    for (var i = 0; i < count; i++) {
      final pop = points[i].pop.clamp(0, 100) / 100.0;
      final barH = math.max(pop > 0 ? 3.0 : 1.5, pop * (size.height - 6));
      final cx = slotW * (i + 0.5);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, size.height - barH, barW, barH),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = accent.withValues(
            alpha: pop >= 0.5
                ? 0.88
                : pop >= 0.2
                ? 0.52
                : 0.24,
          ),
      );
    }

    // Smooth humidity overlay line.
    if (count >= 2) {
      final path = Path();
      for (var i = 0; i < count; i++) {
        final hum = points[i].humidity.clamp(0, 100) / 100.0;
        final x = slotW * (i + 0.5);
        final y = size.height - 4 - hum * (size.height - 10);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          final prevHum = points[i - 1].humidity.clamp(0, 100) / 100.0;
          final px = slotW * (i - 0.5);
          final py = size.height - 4 - prevHum * (size.height - 10);
          final midX = (px + x) / 2;
          path.cubicTo(midX, py, midX, y, x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RainHumidityChartPainter old) =>
      old.points != points ||
      old.accent != accent ||
      old.lineColor != lineColor ||
      old.gridColor != gridColor;
}

// ---------------------------------------------------------------------------
// Card 6 (Full Width): Solar Trajectory, Daylight, Twilight & Almanac
// ---------------------------------------------------------------------------

class _SolarCard extends StatelessWidget {
  const _SolarCard({
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
    required this.clockFmt,
    required this.monthDayFmt,
  });

  final _DailyAstroBundle daily;
  final _MinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat clockFmt;
  final DateFormat monthDayFmt;

  static const List<String> _compass16 = [
    'N',
    'NNE',
    'NE',
    'ENE',
    'E',
    'ESE',
    'SE',
    'SSE',
    'S',
    'SSW',
    'SW',
    'WSW',
    'W',
    'WNW',
    'NW',
    'NNW',
  ];

  String _fmtClock(DateTime? utc) =>
      utc == null ? '—' : clockFmt.format(AppTime.taipei(utc));

  String _fmtWindow(DateTime? start, DateTime? end) {
    if (start == null || end == null) return '—';
    return '${_fmtClock(start)}–${_fmtClock(end)}';
  }

  String _fmtDayLength(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = daily.day.sunEvents;
    final altDeg = live.sunLook.altitude * 180 / math.pi;
    final azCompass = _compass16[live.sunLook.compassIndex];
    final altBadge =
        '${l10n.planetAltitude} ${altDeg >= 0 ? '+' : ''}${altDeg.toStringAsFixed(1)}° · $azCompass';

    final lunar = daily.day.lunarDate;
    final lunarText =
        '${lunar.sexagenaryYear} · ${l10n.almanacLunarDate(lunar.isLeapMonth ? l10n.almanacLeapPrefix : '', lunar.month, lunar.day)}';
    final termText =
        '${_solarTermName(l10n, daily.nextSolarTerm)} · ${monthDayFmt.format(AppTime.taipei(daily.nextSolarTermAt))}';

    return _BentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.wb_sunny_outlined,
            title: l10n.sunTitle,
            palette: palette,
            trailing: Text(
              altBadge,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 82,
            child: CustomPaint(
              painter: _SunArcPainter(
                altitudesDeg: daily.day.sunAltitudesDeg,
                nowHourFraction: live.taipeiHourFraction,
                nowAltitudeDeg: altDeg,
                accent: palette.accent,
                foreground: palette.foreground,
                horizonColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          // 4-column headline: Sunrise / Solar Noon / Sunset / Day Length.
          Row(
            children: [
              Expanded(
                child: _MiniColumnStat(
                  label: l10n.sunRise,
                  value: _fmtClock(events.rise),
                  palette: palette,
                ),
              ),
              Expanded(
                child: _MiniColumnStat(
                  label: l10n.sunNoon,
                  value: _fmtClock(events.noon),
                  palette: palette,
                ),
              ),
              Expanded(
                child: _MiniColumnStat(
                  label: l10n.sunSet,
                  value: _fmtClock(events.set),
                  palette: palette,
                ),
              ),
              Expanded(
                child: _MiniColumnStat(
                  label: l10n.sunDayLength,
                  value: _fmtDayLength(events.dayLength),
                  palette: palette,
                ),
              ),
            ],
          ),
          _Hairline(color: palette.divider),
          // Twilight & photography light windows.
          _MetricLine(
            label: l10n.sunGoldenHourMorning,
            value: _fmtWindow(events.blueMorningStart, events.goldenMorningEnd),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.sunGoldenHourEvening,
            value: _fmtWindow(events.goldenEveningStart, events.blueEveningEnd),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.sunTwilightCivil,
            value: _fmtWindow(events.civilDawn, events.civilDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.sunTwilightNautical,
            value: _fmtWindow(events.nauticalDawn, events.nauticalDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.sunTwilightAstronomical,
            value: _fmtWindow(events.astronomicalDawn, events.astronomicalDusk),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          // Lunar calendar & next solar term strip.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              _CompactStatChip(
                icon: Icons.calendar_today_outlined,
                label: '${l10n.almanacLunar} · $lunarText',
                palette: palette,
              ),
              _CompactStatChip(
                icon: Icons.eco_outlined,
                label: '${l10n.solarTermNext} · $termText',
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SunArcPainter extends CustomPainter {
  const _SunArcPainter({
    required this.altitudesDeg,
    required this.nowHourFraction,
    required this.nowAltitudeDeg,
    required this.accent,
    required this.foreground,
    required this.horizonColor,
  });

  final List<double> altitudesDeg;
  final double nowHourFraction;
  final double nowAltitudeDeg;
  final Color accent;
  final Color foreground;
  final Color horizonColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (altitudesDeg.length < 2 || size.width <= 0 || size.height <= 0) return;

    var minAlt = -45.0;
    var maxAlt = 45.0;
    for (final a in altitudesDeg) {
      if (a < minAlt) minAlt = a;
      if (a > maxAlt) maxAlt = a;
    }
    final padTop = 10.0;
    final padBot = 8.0;
    final usableH = size.height - padTop - padBot;
    final span = math.max(20.0, maxAlt - minAlt);

    double yForAlt(double alt) =>
        padTop + (1 - ((alt - minAlt) / span).clamp(0.0, 1.0)) * usableH;

    final horizonY = yForAlt(0);

    // Subtle twilight band between 0° and -6°.
    final twilightBottomY = yForAlt(-6);
    canvas.drawRect(
      Rect.fromLTRB(0, horizonY, size.width, twilightBottomY),
      Paint()..color = accent.withValues(alpha: 0.08),
    );

    // Build smooth Catmull-Rom solar path.
    final stepX = size.width / (altitudesDeg.length - 1);
    final path = _smoothCurvePath([
      for (var i = 0; i < altitudesDeg.length; i++)
        Offset(i * stepX, yForAlt(altitudesDeg[i])),
    ]);

    // Clip above horizon to paint sunlit dome glow.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, horizonY));
    final fillPath = Path.from(path)
      ..lineTo(size.width, horizonY)
      ..lineTo(0, horizonY)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.34),
            accent.withValues(alpha: 0.04),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizonY)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Below-horizon night curve.
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = foreground.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Dashed horizon line at 0°.
    final dashPaint = Paint()
      ..color = horizonColor
      ..strokeWidth = 1.0;
    const dashW = 5.0;
    const gapW = 4.0;
    for (var x = 0.0; x < size.width; x += dashW + gapW) {
      canvas.drawLine(
        Offset(x, horizonY),
        Offset(math.min(x + dashW, size.width), horizonY),
        dashPaint,
      );
    }

    // Live sun orb marker at current Taipei hour.
    final nowX = (nowHourFraction.clamp(0.0, 24.0) / 24.0) * size.width;
    final nowY = yForAlt(nowAltitudeDeg);
    final isDay = nowAltitudeDeg >= 0;
    final orbColor = isDay ? accent : foreground.withValues(alpha: 0.72);
    canvas.drawCircle(
      Offset(nowX, nowY),
      9.0,
      Paint()..color = orbColor.withValues(alpha: 0.26),
    );
    canvas.drawCircle(Offset(nowX, nowY), 4.8, Paint()..color = foreground);
    canvas.drawCircle(Offset(nowX, nowY), 2.8, Paint()..color = orbColor);
  }

  @override
  bool shouldRepaint(covariant _SunArcPainter old) =>
      old.altitudesDeg != altitudesDeg ||
      old.nowHourFraction != nowHourFraction ||
      old.nowAltitudeDeg != nowAltitudeDeg ||
      old.accent != accent ||
      old.foreground != foreground ||
      old.horizonColor != horizonColor;
}

// ---------------------------------------------------------------------------
// Card 7: Moon Phase Disc & Rise/Set
// ---------------------------------------------------------------------------

class _MoonCard extends StatelessWidget {
  const _MoonCard({
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
    required this.clockFmt,
    required this.monthDayFmt,
    required this.intFmt,
  });

  final _DailyAstroBundle daily;
  final _MinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat clockFmt;
  final DateFormat monthDayFmt;
  final NumberFormat intFmt;

  String _moonEventLabel(DateTime? utc) {
    if (utc != null) return clockFmt.format(AppTime.taipei(utc));
    return live.moonAboveHorizon ? l10n.moonAlwaysUp : l10n.moonNoEvent;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = live.moonPhase;
    final illumPct = (phase.brightness * 100).round();

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.dark_mode_outlined,
            title: l10n.moonTitle,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              SizedBox.square(
                dimension: 46,
                child: CustomPaint(
                  painter: _MoonDiscPainter(
                    phaseAngle: phase.angle,
                    litColor: palette.skyIsLight
                        ? const Color(0xFFFFFAEB)
                        : Colors.white,
                    glowColor: palette.accent,
                    unlitColor: palette.skyIsLight
                        ? palette.foreground.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.30),
                    rimColor: palette.skyIsLight
                        ? palette.foreground.withValues(alpha: 0.24)
                        : palette.divider,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _moonPhaseName(l10n, phase.name),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: palette.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$illumPct% · ${phase.ageInDays.toStringAsFixed(1)} ${l10n.moonDays}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          _Hairline(color: palette.divider),
          _MetricLine(
            label: l10n.moonRise,
            value: _moonEventLabel(daily.day.moonRiseSet.rise),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.moonSet,
            value: _moonEventLabel(daily.day.moonRiseSet.set),
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.moonDistance,
            value: '${intFmt.format(phase.distanceKm.round())} km',
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.moonNextFullMoon,
            value: monthDayFmt.format(AppTime.taipei(daily.day.nextFullMoon)),
            palette: palette,
          ),
        ],
      ),
    );
  }
}

class _MoonDiscPainter extends CustomPainter {
  const _MoonDiscPainter({
    required this.phaseAngle,
    required this.litColor,
    required this.glowColor,
    required this.unlitColor,
    required this.rimColor,
  });

  final double phaseAngle;
  final Color litColor;
  final Color glowColor;
  final Color unlitColor;
  final Color rimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 2;

    // Subtle soft glow behind lit moon.
    canvas.drawCircle(
      center,
      r + 1.5,
      Paint()..color = glowColor.withValues(alpha: 0.14),
    );

    // Base unlit lunar sphere.
    canvas.drawCircle(center, r, Paint()..color = unlitColor);

    // Build exact illuminated crescent / quarter / gibbous / full path.
    final angle = ((phaseAngle % (2 * math.pi)) + 2 * math.pi) % (2 * math.pi);
    final waxing = angle <= math.pi;
    final cosPhase = math.cos(angle);

    const steps = 28;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = -math.pi / 2 + math.pi * (i / steps);
      final cosT = math.cos(t);
      final sinT = math.sin(t);
      final x = center.dx + (waxing ? r * cosT : -r * cosT);
      final y = center.dy + r * sinT;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final t = -math.pi / 2 + math.pi * (i / steps);
      final cosT = math.cos(t);
      final sinT = math.sin(t);
      final x =
          center.dx + (waxing ? r * cosPhase * cosT : -r * cosPhase * cosT);
      final y = center.dy + r * sinT;
      path.lineTo(x, y);
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()..color = Color.lerp(litColor, glowColor, 0.16)!,
    );

    // Crisp lunar limb rim.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = rimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _MoonDiscPainter old) =>
      old.phaseAngle != phaseAngle ||
      old.litColor != litColor ||
      old.glowColor != glowColor ||
      old.unlitColor != unlitColor ||
      old.rimColor != rimColor;
}

// ---------------------------------------------------------------------------
// Card 8: Astronomical Tidal Forcing
// ---------------------------------------------------------------------------

class _TideCard extends StatelessWidget {
  const _TideCard({
    required this.daily,
    required this.live,
    required this.palette,
    required this.l10n,
    required this.clockFmt,
  });

  final _DailyAstroBundle daily;
  final _MinuteAstroSnapshot live;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat clockFmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tide = live.tideNow;
    final phaseLabel = switch (tide.phase) {
      TidePhase.spring => l10n.tideSpring,
      TidePhase.middling => l10n.tideMiddling,
      TidePhase.neap => l10n.tideNeap,
    };
    final pullPct = ((tide.distanceFactor - 1.0) * 100).round();
    final pullText = '${pullPct >= 0 ? '+' : ''}$pullPct%';
    final eqText =
        '${tide.equilibriumMetres >= 0 ? '+' : ''}${tide.equilibriumMetres.toStringAsFixed(2)} m';

    final highs = daily.day.tideExtremes
        .where((e) => e.isHigh)
        .map((e) => clockFmt.format(AppTime.taipei(e.at)))
        .take(2)
        .join(' · ');
    final lows = daily.day.tideExtremes
        .where((e) => !e.isHigh)
        .map((e) => clockFmt.format(AppTime.taipei(e.at)))
        .take(2)
        .join(' · ');

    return _BentoCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.waves_outlined,
            title: l10n.tideTitle,
            palette: palette,
            trailing: Text(
              phaseLabel,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 46,
            child: CustomPaint(
              painter: _TideWavePainter(
                metres: daily.day.tideCurveMetres,
                nowHourFraction: live.taipeiHourFraction,
                nowMetres: tide.equilibriumMetres,
                accent: palette.accent,
                foreground: palette.foreground,
                midlineColor: palette.divider,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          _Hairline(color: palette.divider),
          _MetricLine(
            label: l10n.tideHigh,
            value: highs.isEmpty ? '—' : highs,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.tideLow,
            value: lows.isEmpty ? '—' : lows,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.tideLunarDistanceFactor,
            value: pullText,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MetricLine(
            label: l10n.tideEquilibrium,
            value: eqText,
            palette: palette,
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            l10n.tideDisclaimer,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.secondary.withValues(alpha: 0.78),
              fontSize: 9.5,
              height: 1.25,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _TideWavePainter extends CustomPainter {
  const _TideWavePainter({
    required this.metres,
    required this.nowHourFraction,
    required this.nowMetres,
    required this.accent,
    required this.foreground,
    required this.midlineColor,
  });

  final List<double> metres;
  final double nowHourFraction;
  final double nowMetres;
  final Color accent;
  final Color foreground;
  final Color midlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (metres.length < 2 || size.width <= 0 || size.height <= 0) return;

    var maxAbs = 0.25;
    for (final m in metres) {
      if (m.abs() > maxAbs) maxAbs = m.abs();
    }
    final pad = 6.0;
    final midY = size.height / 2;
    final amp = (size.height / 2 - pad);

    double yFor(double v) => midY - (v / maxAbs).clamp(-1.0, 1.0) * amp;

    // Mean equilibrium line.
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = midlineColor
        ..strokeWidth = 0.8,
    );

    final stepX = size.width / (metres.length - 1);
    final path = _smoothCurvePath([
      for (var i = 0; i < metres.length; i++)
        Offset(i * stepX, yFor(metres[i])),
    ]);

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );

    final nowX = (nowHourFraction.clamp(0.0, 24.0) / 24.0) * size.width;
    final nowY = yFor(nowMetres);
    canvas.drawCircle(Offset(nowX, nowY), 4.0, Paint()..color = foreground);
    canvas.drawCircle(Offset(nowX, nowY), 2.2, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _TideWavePainter old) =>
      old.metres != metres ||
      old.nowHourFraction != nowHourFraction ||
      old.nowMetres != nowMetres ||
      old.accent != accent ||
      old.foreground != foreground ||
      old.midlineColor != midlineColor;
}

// ---------------------------------------------------------------------------
// Card 9 (Full Width): Nearest Weather Station Telemetry
// ---------------------------------------------------------------------------

class _StationTelemetryCard extends StatelessWidget {
  const _StationTelemetryCard({
    required this.realtime,
    required this.forecast,
    required this.palette,
    required this.l10n,
    required this.clockFmt,
  });

  final WeatherRealtime realtime;
  final WeatherForecast? forecast;
  final HomeWeatherPalette palette;
  final AppLocalizations l10n;
  final DateFormat clockFmt;

  void _openOnMap(BuildContext context) {
    final handoff = Provider.of<MapStationHandoff?>(context, listen: false);
    final router = GoRouter.maybeOf(context);
    if (handoff == null || router == null) return;
    handoff.request(
      layerId: 'temperature',
      stationId: realtime.id,
      latitude: realtime.station.latitude,
      longitude: realtime.station.longitude,
    );
    router.goNamed(AppRoutes.map);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final st = realtime.station;
    final obsClock = clockFmt.format(
      AppTime.taipei(
        DateTime.fromMillisecondsSinceEpoch(realtime.time * 1000, isUtc: true),
      ),
    );
    final forecastClock = forecast != null && forecast!.updateTime > 0
        ? clockFmt.format(AppTime.taipei(forecast!.updatedAt))
        : null;
    final latDir = st.latitude >= 0 ? 'N' : 'S';
    final lngDir = st.longitude >= 0 ? 'E' : 'W';
    final coordLabel =
        '${st.latitude.abs().toStringAsFixed(3)}°$latDir, ${st.longitude.abs().toStringAsFixed(3)}°$lngDir';

    return _BentoCard(
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitleRow(
            icon: Icons.sensors_outlined,
            title: l10n.eventFactStation,
            palette: palette,
            trailing: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.cardInnerFill,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs + 2,
                  vertical: 2,
                ),
                child: Text(
                  realtime.id,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.secondary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  st.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: palette.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: () => _openOnMap(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            l10n.homeViewOnMap,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: palette.accent,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          _Hairline(color: palette.divider),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs + 2,
            children: [
              _CompactStatChip(
                icon: Icons.near_me_outlined,
                label:
                    '${l10n.moonDistance} · ${st.distance.toStringAsFixed(1)} km',
                palette: palette,
              ),
              _CompactStatChip(
                icon: Icons.terrain_outlined,
                label: '${l10n.homeDetailElevation} · ${st.altitude.round()} m',
                palette: palette,
              ),
              _CompactStatChip(
                icon: Icons.schedule_outlined,
                label: obsClock,
                palette: palette,
              ),
              if (forecastClock != null)
                _CompactStatChip(
                  icon: Icons.update_outlined,
                  label: l10n.homeRainTrendUpdated(forecastClock),
                  palette: palette,
                ),
              _CompactStatChip(
                icon: Icons.my_location_outlined,
                label: coordLabel,
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared micro-widgets & l10n mappers
// ---------------------------------------------------------------------------

class _MiniColumnStat extends StatelessWidget {
  const _MiniColumnStat({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: palette.secondary,
            fontSize: 10.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactStatChip extends StatelessWidget {
  const _CompactStatChip({
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.cardInnerFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs + 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: palette.accent),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: palette.foreground,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Path _smoothCurvePath(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final p0 = i == 0 ? pts[i] : pts[i - 1];
    final p1 = pts[i];
    final p2 = pts[i + 1];
    final p3 = i + 2 < pts.length ? pts[i + 2] : pts[i + 1];
    final cp1 = Offset(
      p1.dx + (p2.dx - p0.dx) / 6,
      p1.dy + (p2.dy - p0.dy) / 6,
    );
    final cp2 = Offset(
      p2.dx - (p3.dx - p1.dx) / 6,
      p2.dy - (p3.dy - p1.dy) / 6,
    );
    path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
  }
  return path;
}

String _moonPhaseName(AppLocalizations l10n, MoonPhaseName name) =>
    switch (name) {
      MoonPhaseName.newMoon => l10n.moonPhaseNew,
      MoonPhaseName.waxingCrescent => l10n.moonPhaseWaxingCrescent,
      MoonPhaseName.firstQuarter => l10n.moonPhaseFirstQuarter,
      MoonPhaseName.waxingGibbous => l10n.moonPhaseWaxingGibbous,
      MoonPhaseName.fullMoon => l10n.moonPhaseFull,
      MoonPhaseName.waningGibbous => l10n.moonPhaseWaningGibbous,
      MoonPhaseName.lastQuarter => l10n.moonPhaseLastQuarter,
      MoonPhaseName.waningCrescent => l10n.moonPhaseWaningCrescent,
    };

String _solarTermName(AppLocalizations l10n, SolarTerm term) => switch (term) {
  SolarTerm.vernalEquinox => l10n.solarTermVernalEquinox,
  SolarTerm.pureBrightness => l10n.solarTermPureBrightness,
  SolarTerm.grainRain => l10n.solarTermGrainRain,
  SolarTerm.startOfSummer => l10n.solarTermStartOfSummer,
  SolarTerm.grainFull => l10n.solarTermGrainFull,
  SolarTerm.grainInEar => l10n.solarTermGrainInEar,
  SolarTerm.summerSolstice => l10n.solarTermSummerSolstice,
  SolarTerm.minorHeat => l10n.solarTermMinorHeat,
  SolarTerm.majorHeat => l10n.solarTermMajorHeat,
  SolarTerm.startOfAutumn => l10n.solarTermStartOfAutumn,
  SolarTerm.endOfHeat => l10n.solarTermEndOfHeat,
  SolarTerm.whiteDew => l10n.solarTermWhiteDew,
  SolarTerm.autumnalEquinox => l10n.solarTermAutumnalEquinox,
  SolarTerm.coldDew => l10n.solarTermColdDew,
  SolarTerm.frostDescent => l10n.solarTermFrostDescent,
  SolarTerm.startOfWinter => l10n.solarTermStartOfWinter,
  SolarTerm.minorSnow => l10n.solarTermMinorSnow,
  SolarTerm.majorSnow => l10n.solarTermMajorSnow,
  SolarTerm.winterSolstice => l10n.solarTermWinterSolstice,
  SolarTerm.minorCold => l10n.solarTermMinorCold,
  SolarTerm.majorCold => l10n.solarTermMajorCold,
  SolarTerm.startOfSpring => l10n.solarTermStartOfSpring,
  SolarTerm.rainWater => l10n.solarTermRainWater,
  SolarTerm.awakeningOfInsects => l10n.solarTermAwakeningOfInsects,
};
