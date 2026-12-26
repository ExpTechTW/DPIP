/// The weather feeds of the home sheet: how long each answer may be reused, what
/// is asked of the repositories, and which answers are refused.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_exception.dart';
import 'package:dpip/features/home/presentation/home_weather_cache.dart';
import 'package:dpip/features/home/presentation/home_widget_publication.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';

/// The four products Home keeps, each with its own reuse window.
///
/// ExpTech checks realtime every minute, updates the forecast every 15 minutes
/// and samples station trends hourly. Keep the minute-bucket rain product short
/// too. These are reuse windows, never polling intervals.
final class HomeWeatherFeeds {
  HomeWeatherFeeds(Duration Function() now)
    : observations = HomeWeatherCache(
        now,
        observationTtl,
        nullMeansAbsent: true,
      ),
      forecasts = HomeWeatherCache(
        now,
        const Duration(minutes: 5),
        older: (old, next) => next.updateTime < old.updateTime,
      ),
      rain = HomeWeatherCache(
        now,
        const Duration(minutes: 1),
        older: (old, next) =>
            old.hasSourceTime &&
            next.hasSourceTime &&
            next.startSecond < old.startSecond,
      ),
      trends = HomeWeatherCache(
        now,
        const Duration(minutes: 5),
        older: (old, next) =>
            old.times.isNotEmpty &&
            (next.times.isEmpty || next.times.last < old.times.last),
      );

  static const observationTtl = Duration(minutes: 1);

  // Town includes the code and centroid. The Widget source is another input
  // to observation publication. None of these HTTP requests uses the locale.
  final HomeWeatherCache<HomeObservationKey, WeatherRealtime?> observations;
  final HomeWeatherCache<String, WeatherForecast> forecasts;
  final HomeWeatherCache<String, RainHourTrend> rain;
  // Home requests only range=24h, keyed by resolved station, not township.
  final HomeWeatherCache<String, WeatherTrend> trends;

  int get pendingCount =>
      observations.pendingCount +
      forecasts.pendingCount +
      rain.pendingCount +
      trends.pendingCount;

  int get length =>
      observations.length + forecasts.length + rain.length + trends.length;

  void clear() {
    observations.clear();
    forecasts.clear();
    rain.clear();
    trends.clear();
  }
}

/// The repositories normally fold transport and decode exceptions into Err.
/// Attach a handler at dispatch, even if another product or reservation stalls
/// and this generation is abandoned before its caller can await it.
Future<Result<T>> guardWeatherRequest<T>(
  Future<Result<T>> Function() send,
) async {
  try {
    return await send();
  } catch (error, stack) {
    Log.handle(error, stack, 'Home weather request');
    return Err(mapException(error));
  }
}

/// Why [result] is not a fresh answer: its failure, or the one behind a stale
/// value.
Failure? weatherProblem<T>(Result<T> result) => switch (result) {
  Err(:final failure) => failure,
  Ok(:final stale) => stale?.failure,
};

/// Refuses an observation without a usable time.
Failure? checkObservationTime(WeatherRealtime value) =>
    value.time <= 0 || value.time > 253402300799
    ? const DecodeFailure('Invalid weather observation time')
    : null;

/// Refuses a forecast without a usable time.
Failure? checkForecastTime(WeatherForecast value) =>
    value.updateTime < 0 || value.updateTime > 253402300799999
    ? const DecodeFailure('Invalid forecast time')
    : null;

/// The 24 hour trend of [stationId], refused when it is another station's or
/// another range. A station may lack a trend.
Future<Result<WeatherTrend>> requestStationTrend(
  MeteorWeatherRepository repository,
  String stationId,
) async {
  final Result<WeatherTrend> result;
  try {
    result = await repository.trend(stationId, range: '24h');
  } on UnimplementedError {
    return const Err(NoDataFailure('Station trend unavailable'));
  } on NoSuchMethodError {
    return const Err(NoDataFailure('Station trend unavailable'));
  }
  final trend = result.valueOrNull;
  if (trend != null && (trend.id != stationId || trend.range != '24h')) {
    return const Err(DecodeFailure('Unexpected station or trend range'));
  }
  if (trend != null &&
      trend.times.any((time) => time < 0 || time > 253402300799)) {
    return const Err(DecodeFailure('Invalid station trend time'));
  }
  return result;
}

/// Debug line: the GPS fix (3 decimals) plus the nearest-station realtime
/// result the fetch resolved, for verifying what the device saw. The fix may
/// still be inside its (up to 10s) timeout window — it only annotates the
/// log, so it's awaited here, after the sheet has already updated.
Future<void> logHomeObservation(
  String code,
  Future<GpsFix?>? gpsFuture,
  WeatherRealtime value,
) async {
  final gps = await gpsFuture;
  final coords = gps == null
      ? 'no-fix'
      : '${gps.lat.toStringAsFixed(3)},${gps.lng.toStringAsFixed(3)}';
  final data = value.data;
  Log.debug(
    // l10n-ignore: debug log line, not user-facing display text
    '所在地 code=$code gps=$coords → '
    '${value.station.name}(${value.station.distance.toStringAsFixed(1)} km) '
    'weather=${data.weather}(${data.weatherCode}) '
    'temp=${data.temperature?.toStringAsFixed(1)}°C '
    'rain=${data.rain?.toStringAsFixed(1)} mm '
    'wind=${data.wind.speed?.toStringAsFixed(1)} m/s',
  );
}
