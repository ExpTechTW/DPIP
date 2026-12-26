/// Expanded Page 2 telemetry Bento dashboard for the Home weather sheet.
///
/// Surfaces every live sensor reading from [WeatherRealtime], 24-hour
/// aggregates from [WeatherForecast], and offline astronomical ephemerides
/// ([SunEvents], [MoonPhase], [MoonRiseSet], [LunisolarCalendar], [SolarTerms],
/// and [TidalForcing]) in a dense, sky-adaptive Bento grid.
library;

import 'dart:math' as math;

import 'package:astro/astro.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/detail_card_parts.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/humidity_dew_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/moon_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/pressure_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/rain_wind_profile_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/solar_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/station_telemetry_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/tide_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/visibility_sunshine_card.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_detail_summaries.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/weather_readings.dart';
import 'package:dpip/features/home/presentation/widgets/weather_detail/wind_card.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/astro/taipei_day.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:weather_sky/weather_sky.dart';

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

  @override
  State<HomeWeatherDetailGrid> createState() => _HomeWeatherDetailGridState();
}

class _HomeWeatherDetailGridState extends State<HomeWeatherDetailGrid> {
  static const int _inkSteps = 8;
  static const double _standardPressureHpa = 1013.25;
  static const double _bentoGutter = AppSpacing.sm + 2;
  static const double _rowGap = AppSpacing.md;
  static final DateFormat _monthDayFmt = DateFormat('MM/dd');
  static final NumberFormat _intFmt = NumberFormat('#,##0');

  WeatherForecast? _cachedForecast;
  int? _forecastHour;
  HomeForecastSummary? _forecastSummary;

  WeatherTrend? _cachedTrend;
  HomeTrendSummary? _trendSummary;

  (int dayKey, int latKey, int lngKey)? _dailyAstroKey;
  HomeDailyAstroBundle? _dailyAstro;

  (int utcMinute, int latKey, int lngKey)? _minuteAstroKey;
  HomeMinuteAstroSnapshot? _minuteAstro;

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
        : HomeWeatherReadings.standardPressureHpa(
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
        HomeBentoRow(
          singleColumn: singleColumn,
          gutter: _bentoGutter,
          left: HomeWindCard(
            data: data,
            summary: summary,
            trendSummary: trendSummary,
            palette: palette,
            l10n: l10n,
          ),
          right: HomeHumidityDewCard(
            data: data,
            summary: summary,
            palette: palette,
            l10n: l10n,
          ),
        ),
        const SizedBox(height: _rowGap),

        // Row 2: Barometric Pressure Arc Gauge + Visibility / Sunshine / Range.
        HomeBentoRow(
          singleColumn: singleColumn,
          gutter: _bentoGutter,
          left: HomePressureCard(
            pressure: pressure,
            referenceHpa: referencePressureHpa,
            trendSummary: trendSummary,
            palette: palette,
            l10n: l10n,
          ),
          right: HomeVisibilitySunshineCard(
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
          HomeRainWindProfileCard(
            points: forecast.forecast,
            summary: summary,
            palette: palette,
            l10n: l10n,
          ),
        ],

        // Row 4: Full-width Solar Trajectory, Twilight, Golden/Blue Hour & Almanac.
        if (dailyAstro != null && minuteAstro != null) ...[
          const SizedBox(height: _rowGap),
          HomeSolarCard(
            daily: dailyAstro,
            live: minuteAstro,
            palette: palette,
            l10n: l10n,
            monthDayFmt: _monthDayFmt,
          ),
          const SizedBox(height: _rowGap),

          // Row 5: Moon Phase & Rise/Set + Astronomical Tidal Forcing.
          HomeBentoRow(
            singleColumn: singleColumn,
            gutter: _bentoGutter,
            left: HomeMoonCard(
              daily: dailyAstro,
              live: minuteAstro,
              palette: palette,
              l10n: l10n,
              monthDayFmt: _monthDayFmt,
              intFmt: _intFmt,
            ),
            right: HomeTideCard(
              daily: dailyAstro,
              live: minuteAstro,
              palette: palette,
              l10n: l10n,
            ),
          ),
        ],

        // Row 6: Full-width Nearest Weather Station Telemetry & Map Handoff.
        if (realtime != null) ...[
          const SizedBox(height: _rowGap),
          HomeStationTelemetryCard(
            realtime: realtime,
            forecast: forecast,
            palette: palette,
            l10n: l10n,
          ),
        ],
      ],
    );
  }

  HomeForecastSummary? _summarizeForecast(WeatherForecast? forecast, int hour) {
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
    final summary = HomeForecastSummary(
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

  HomeTrendSummary? _summarizeTrend(WeatherTrend? trend) {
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

    final summary = HomeTrendSummary(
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

  HomeDailyAstroBundle _resolveDailyAstro(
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

    final dayStartUtc = taipeiDayStart(utcNow);

    final sunEvents = SunEvents.of(dayStartUtc, latitude: lat, longitude: lng);
    final sunAltitudesDeg = List<double>.generate(25, (hour) {
      final at = dayStartUtc.add(Duration(hours: hour));
      return SunEvents.lookFrom(at, latitude: lat, longitude: lng).altitude *
          180 /
          math.pi;
    }, growable: false);

    final moonRiseSet = MoonRiseSet.of(
      dayStartUtc,
      latitude: lat,
      longitude: lng,
    );
    final nextFullMoon = MoonPhase.nextFullMoon(dayStartUtc);
    final nextNewMoon = MoonPhase.nextNewMoon(dayStartUtc);
    final lunarDate = LunisolarCalendar.of(utcNow);
    final (nextTerm, nextTermAt) = SolarTerms.upcoming(utcNow);

    final tideExtremes = TidalForcing.extremes(
      dayStartUtc,
      latitude: lat,
      longitude: lng,
    );
    final tideCurveMetres = List<double>.generate(25, (hour) {
      final at = dayStartUtc.add(Duration(hours: hour));
      return TidalForcing.at(
        at,
        latitude: lat,
        longitude: lng,
      ).equilibriumMetres;
    }, growable: false);

    final bundle = HomeDailyAstroBundle(
      sunEvents: sunEvents,
      sunAltitudesDeg: sunAltitudesDeg,
      moonRiseSet: moonRiseSet,
      nextFullMoon: nextFullMoon,
      nextNewMoon: nextNewMoon,
      lunarDate: lunarDate,
      nextSolarTerm: nextTerm,
      nextSolarTermAt: nextTermAt,
      tideExtremes: tideExtremes,
      tideCurveMetres: tideCurveMetres,
    );
    _dailyAstroKey = key;
    _dailyAstro = bundle;
    return bundle;
  }

  HomeMinuteAstroSnapshot _resolveMinuteAstro(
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

    final snapshot = HomeMinuteAstroSnapshot(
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
