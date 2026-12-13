/// Loads the home header's realtime weather, the township 24h forecast, and the
/// next-hour rain trend.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/features/weather/domain/weather_trend.dart';
import 'package:flutter/foundation.dart';

typedef RealtimeWeatherLoadedCallback = Future<void> Function(
  String regionCode,
  WeatherRealtime weather,
);

/// Fetches nearest-station realtime weather, the township hourly forecast, and
/// the next-hour rain trend for the home sheet, following the selected
/// [RegionStore] township. 全國 has no point weather — [areaCode] is null and
/// all feeds stay cleared. Reloads when the area changes; the last values are
/// kept while a new fetch runs so the sheet never blanks.
///
/// [gpsFix] supplies the live GPS coordinate (nullable when unavailable) for
/// the debug log — the realtime request itself goes to the township centre,
/// so the fix is logged alongside rather than used to fetch.
class HomeWeatherController extends ChangeNotifier {
  HomeWeatherController(
    this._repository,
    this._hourTrendRepository,
    this._regions,
    this._directory, {
    this.reservePublication,
    this.gpsFix,
    this.onRealtimeLoaded,
  }) {
    _regions.addListener(_sync);
    _sync();
  }

  final MeteorWeatherRepository _repository;
  final RainHourTrendRepository _hourTrendRepository;
  final RegionStore _regions;
  final TownDirectory _directory;

  bool _hasSyncedRegion = false;

  /// Reserves the publication order before a native worker can overtake Home.
  final Future<RealtimeWeatherLoadedCallback?> Function(
    String source,
    RealtimeWeatherLoadedCallback publish,
  )?
  reservePublication;

  /// Live GPS fix for the debug log; null when unavailable.
  final Future<GpsFix?> Function()? gpsFix;
  final RealtimeWeatherLoadedCallback? onRealtimeLoaded;

  WeatherRealtime? _weather;
  String? _weatherCode;
  WeatherTrend? _stationTrend;
  String? _stationTrendCode;
  WeatherForecast? _forecast;
  RainHourTrend? _hourTrend;
  bool _loading = false;
  Failure? _failure;
  Failure? _forecastFailure;
  Failure? _hourTrendFailure;
  String? _loadedCode;
  int _requestGeneration = 0;
  int _widgetGeneration = 0;
  bool _wasCurrent = false;

  /// The latest realtime observation, or null before the first load / at sea.
  WeatherRealtime? get weather => _weather;

  /// The township code [weather] belongs to — null before the first load. The
  /// header shows readings only when this matches the currently selected area,
  /// so a stale (previous-area) observation never masquerades as the new one
  /// while its fetch runs.
  String? get weatherCode => _weatherCode;

  /// The nearest station's 24-hour observation trend (`/weather/trend/:id`).
  ///
  /// `/weather/realtime` omits barometric pressure (`-99`) on automatic (`C0*`,
  /// `G2*`) and high-altitude synoptic stations, whereas the station trend
  /// endpoint supplies real hourly station pressure, 3-hour tendency, and
  /// exact 1° wind direction for ~850 stations across Taiwan.
  WeatherTrend? get stationTrend => _stationTrend;

  /// The township code [stationTrend] belongs to — matched against [areaCode]
  /// so a previous area's trend never bleeds across a region switch.
  String? get stationTrendCode => _stationTrendCode;

  /// The latest township 24h forecast, or null before the first load / no code.
  WeatherForecast? get forecast => _forecast;

  /// The next-hour per-minute rain trend, or null before the first load /
  /// no code.
  RainHourTrend? get hourTrend => _hourTrend;

  /// Whether a fetch is in flight.
  bool get loading => _loading;

  /// The last realtime failure, if the most recent fetch failed.
  Failure? get failure => _failure;

  /// The last forecast failure, if the most recent forecast fetch failed.
  Failure? get forecastFailure => _forecastFailure;

  /// The last rain-trend failure, if the most recent trend fetch failed.
  Failure? get hourTrendFailure => _hourTrendFailure;

  /// The township code driving the weather. Null for 全國 (no point weather) and
  /// for 所在地 without a GPS fix.
  String? get areaCode => _regions.selectedCode;

  /// Whether changing the widget source within one township starts a load.
  bool get hasWidgetPublication =>
      reservePublication != null || onRealtimeLoaded != null;

  /// Re-fetches the current area even though it has not changed — the
  /// pull-to-refresh / tab-reappear entry point.
  Future<void> refresh() async {
    final code = areaCode;
    final town = code == null ? null : _directory.byCode(code);
    if (town == null || code == null) return;
    await _load(code, town.lat, town.lng);
  }

  void _sync() {
    final previousWidgetGeneration = _widgetGeneration;
    final code = areaCode;

    // A township reading can stay visible in Home across a source change.
    // An in-flight request cannot publish it for a different widget source.
    final current = _regions.selected is CurrentArea;
    if (current != _wasCurrent) {
      _wasCurrent = current;
      _widgetGeneration++;
    }
    if (_hasSyncedRegion && code == _loadedCode) {
      // Both reserved and callback-only publication need a fresh observation
      // for the selected source. Preserve the other widget snapshots.
      final sourceChanged = previousWidgetGeneration != _widgetGeneration;
      if (sourceChanged && hasWidgetPublication) {
        unawaited(refresh());
      }
      return;
    }

    _hasSyncedRegion = true;
    _loadedCode = code;

    final town = code == null ? null : _directory.byCode(code);
    if (town == null || code == null) {
      _requestGeneration += 1;
      _weather = null;
      _weatherCode = null;
      _stationTrend = null;
      _stationTrendCode = null;
      _forecast = null;
      _hourTrend = null;
      _loading = false;
      _failure = null;
      _forecastFailure = null;
      _hourTrendFailure = null;
      notifyListeners();
      return;
    }
    _load(code, town.lat, town.lng);
  }

  Future<void> _load(String code, double lat, double lng) async {
    final requestGeneration = ++_requestGeneration;
    final widgetGeneration = _widgetGeneration;

    _loading = true;
    _failure = null;
    _forecastFailure = null;
    _hourTrendFailure = null;
    notifyListeners();

    // The debug GPS read rides alongside the data fetches, never ahead of
    // them: a fix without a fresh cache sits in its 10s timeout window, and it
    // only annotates the log — awaiting it here would hold the sheet's new
    // readings in limbo for nothing the user can see.
    final gpsFuture = gpsFix?.call();
    final forecastFuture = _repository.forecast(code);
    final hourTrendFuture = _hourTrendRepository.hourTrend(code);
    final reserve = reservePublication;
    final publish = this.onRealtimeLoaded;
    final onRealtimeLoaded = reserve == null || publish == null
        ? publish
        : await reserve(
            _regions.selected is CurrentArea
                ? 'current-location'
                : 'region:$code',
            publish,
          );
    if (requestGeneration != _requestGeneration) return;
    final realtimeFuture = _repository.realtime(lat, lng);
    final realtime = await realtimeFuture;
    final forecast = await forecastFuture;
    final hourTrend = await hourTrendFuture;
    // Region equality alone cannot distinguish two requests for the same area,
    // or A1 from a later A2 after an A → B → A sequence. Only the most recent
    // generation may mutate any state or publish a Widget snapshot.
    if (requestGeneration != _requestGeneration) return;

    _loading = false;
    realtime.when(
      ok: (value) {
        _weather = value;
        _weatherCode = value == null ? null : code;
        if (value == null) {
          _stationTrend = null;
          _stationTrendCode = null;
        } else {
          unawaited(_logRealtime(code, gpsFuture, value));
          unawaited(_loadStationTrend(requestGeneration, code, value.id));

          final callback = onRealtimeLoaded;
          if (callback != null && widgetGeneration == _widgetGeneration) {
            unawaited(callback(code, value));
          }
        }
      },
      err: (failure) {
        _failure = failure;
        _weather = null;
        _weatherCode = null;
        _stationTrend = null;
        _stationTrendCode = null;
      },
    );
    forecast.when(
      ok: (value) => _forecast = value,
      err: (failure) {
        _forecastFailure = failure;
        _forecast = null;
      },
    );
    hourTrend.when(
      ok: (value) => _hourTrend = value,
      err: (failure) {
        _hourTrendFailure = failure;
        _hourTrend = null;
      },
    );
    notifyListeners();
  }

  /// Loads the resolved nearest station's 24-hour observation trend in the
  /// background so Page 1 never waits on it. Tolerates stations absent from
  /// the trend store (404) and minimal test doubles cleanly.
  Future<void> _loadStationTrend(
    int requestGeneration,
    String code,
    String stationId,
  ) async {
    Result<WeatherTrend> result;
    try {
      result = await _repository.trend(stationId, range: '24h');
    } on UnimplementedError {
      return;
    } on NoSuchMethodError {
      return;
    }
    if (requestGeneration != _requestGeneration) return;
    final previous = _stationTrend;
    final previousCode = _stationTrendCode;
    result.when(
      ok: (value) {
        _stationTrend = value;
        _stationTrendCode = code;
      },
      err: (_) {
        _stationTrend = null;
        _stationTrendCode = null;
      },
    );
    if (_stationTrend != previous || _stationTrendCode != previousCode) {
      notifyListeners();
    }
  }

  /// Debug line: the GPS fix (3 decimals) plus the nearest-station realtime
  /// result the fetch resolved, for verifying what the device saw. The fix may
  /// still be inside its (up to 10s) timeout window — it only annotates the
  /// log, so it's awaited here, after the sheet has already updated.
  Future<void> _logRealtime(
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

  @override
  void dispose() {
    _requestGeneration += 1;
    _regions.removeListener(_sync);
    super.dispose();
  }
}
