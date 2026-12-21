/// Loads the home header's realtime weather, the township 24h forecast, and the
/// next-hour rain trend.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_region.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/home/presentation/home_weather_cache.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_forecast.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/features/weather/domain/weather_trend.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;

typedef RealtimeWeatherLoadedCallback = Future<void> Function(
  String regionCode,
  WeatherRealtime weather,
);

/// Fetches nearest-station realtime weather, the township hourly forecast, and
/// the next-hour rain trend for the home sheet, following the selected
/// [RegionStore] township. 全國 has no point weather — [areaCode] is null and
/// all feeds stay cleared. A selection can reuse fresh products synchronously.
/// Retry, tab re-entry and resume revalidate them through [refresh].
///
/// [gpsFix] supplies the live GPS coordinate (nullable when unavailable) for
/// the debug log — the realtime request itself goes to the township centre,
/// so the fix is logged alongside rather than used to fetch.
class HomeWeatherController extends ChangeNotifier with WidgetsBindingObserver {
  HomeWeatherController(
    this._repository,
    this._hourTrendRepository,
    this._regions,
    this._directory, {
    Duration Function()? elapsed,
    this._servers,
    this._binding,
    this.reservePublication,
    this.gpsFix,
    this.onRealtimeLoaded,
  }) : _core = _servers?.core {
    late final clock = SystemElapsed();
    final now = elapsed ?? () => clock.elapsed;
    // ExpTech checks realtime every minute, updates the forecast every 15
    // minutes and samples station trends hourly. Keep the minute-bucket rain
    // product short too. These are reuse windows, never polling intervals.
    _observations = HomeWeatherCache(
      now,
      const Duration(minutes: 1),
      older: (old, next) =>
          old != null &&
          next != null &&
          old.id == next.id &&
          next.time < old.time,
    );
    _forecasts = HomeWeatherCache(
      now,
      const Duration(minutes: 5),
      older: (old, next) => next.updateTime < old.updateTime,
    );
    _rain = HomeWeatherCache(
      now,
      const Duration(minutes: 1),
      older: (old, next) =>
          old.hasSourceTime &&
          next.hasSourceTime &&
          next.startSecond < old.startSecond,
    );
    _trends = HomeWeatherCache(
      now,
      const Duration(minutes: 5),
      older: (old, next) =>
          old.times.isNotEmpty &&
          (next.times.isEmpty || next.times.last < old.times.last),
    );
    _binding?.addObserver(this);
    _servers?.addListener(_syncServer);
    _regions.addListener(_sync);
    _sync();
  }

  final MeteorWeatherRepository _repository;
  final RainHourTrendRepository _hourTrendRepository;
  final RegionStore _regions;
  final TownDirectory _directory;

  final WidgetsBinding? _binding;
  final RegionSelection? _servers;
  CoreRegion? _core;

  // Town includes the code and centroid. The Widget source is another input
  // to observation publication. None of these HTTP requests uses the locale.
  late final HomeWeatherCache<(Town, bool), WeatherRealtime?> _observations;
  late final HomeWeatherCache<String, WeatherForecast> _forecasts;
  late final HomeWeatherCache<String, RainHourTrend> _rain;
  // Home requests only range=24h, keyed by resolved station, not township.
  late final HomeWeatherCache<String, WeatherTrend> _trends;
  Future<void>? _refreshing;

  @visibleForTesting
  int get cachedEntryCount =>
      _observations.length + _forecasts.length + _rain.length + _trends.length;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused) {
      return;
    }
    // Uptime can stop during sleep. Revoke pre-sleep requests and reuse
    // deadlines, leaving RefreshOnAppear responsible for visible-tab reloads.
    _invalidate();
  }

  void _invalidate() {
    _requestGeneration++;
    _refreshing = null;
    _observations.clear();
    _forecasts.clear();
    _rain.clear();
    _trends.clear();
  }

  void _syncServer() {
    if (_core == _servers?.core) return;
    _core = _servers?.core;
    // The Core regions collect independent batches. Rain is a separate host.
    _observations.clear();
    _forecasts.clear();
    _trends.clear();
    _hasSyncedRegion = false;
    _sync();
  }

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

  bool _widgetTap = false;

  /// A Widget deep link is an explicit refresh even for a warm destination.
  /// RegionStore notifies synchronously. Issue exactly one request whether the
  /// tap changes the town, only the source, or neither.
  bool selectFromWidget(WidgetLocationLink request) {
    final before = _requestGeneration;
    _widgetTap = true;
    try {
      if (!request.select(_regions, _directory)) return false;
    } finally {
      _widgetTap = false;
    }
    if (_requestGeneration == before) {
      _refreshing = null;
      unawaited(refresh());
    }
    return true;
  }

  /// Re-fetches the current area even though it has not changed — the
  /// pull-to-refresh / tab-reappear entry point.
  Future<void> refresh() {
    final town = _directory.byCode(areaCode);
    if (town == null) return Future.value();
    final pending = _refreshing;
    if (pending != null) return pending;
    late final Future<void> operation;
    operation = _load(town, refresh: true).whenComplete(() {
      if (identical(_refreshing, operation)) _refreshing = null;
    });
    return _refreshing = operation;
  }

  void _sync() {
    if (hasWidgetPublication) {
      // Current has ONE native slot, even across a GPS round trip. Removing a
      // saved town also retires its snapshot. Keep only live source identities,
      // even if the change happened while another town was selected.
      _observations.removeWhere(
        (key) => key.$2
            ? key.$1.code != _regions.currentCode
            : !_regions.savedCodes.contains(key.$1.code),
      );
    }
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
        _observations.detach();
        _refreshing = null;
        final town = _directory.byCode(code);
        if (town != null) {
          unawaited(_load(town, refresh: _widgetTap, refreshObservation: true));
        }
      }
      return;
    }

    _hasSyncedRegion = true;
    _loadedCode = code;
    _refreshing = null;
    // An outstanding observation with a Widget ticket belongs to the old
    // selection. Even A → B → A must reserve a new publication order.
    if (hasWidgetPublication) _observations.detach();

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
    unawaited(_load(town, refresh: _widgetTap));
  }

  Future<void> _load(
    Town town, {
    bool refresh = false,
    bool refreshObservation = false,
  }) async {
    final generation = ++_requestGeneration;
    final widgetGeneration = _widgetGeneration;
    final code = town.code;
    final key = (town, hasWidgetPublication && _wasCurrent);
    // Restore every fresh product synchronously, even on a revalidation.
    // Clear misses before notifying: forecast and rain have no UI area guard.
    final observation = _observations.read(key);
    _setObservation(code, observation);
    _forecast = _forecasts.read(code);
    _hourTrend = _rain.read(code);
    final revalidate = refresh || refreshObservation;
    _loading =
        revalidate ||
        observation == null ||
        _forecast == null ||
        _hourTrend == null;
    _failure = null;
    _forecastFailure = null;
    _hourTrendFailure = null;
    notifyListeners();
    if (generation != _requestGeneration) return;

    final forecastFuture = refresh || _forecast == null
        ? _forecasts.fetch(
            code,
            () => _repository.forecast(code),
            refresh: refresh,
          )
        : null;
    final rainFuture = refresh || _hourTrend == null
        ? _rain.fetch(
            code,
            () => _hourTrendRepository.hourTrend(code),
            refresh: refresh,
          )
        : null;

    if (revalidate || observation == null) {
      final reserve = reservePublication;
      final publish = onRealtimeLoaded;
      final callback = reserve == null || publish == null
          ? publish
          : await reserve(
              _wasCurrent ? 'current-location' : 'region:$code',
              publish,
            );
      if (generation != _requestGeneration) return;
      final gps = gpsFix?.call();
      final result = await _observations.fetch(
        key,
        () => _repository.realtime(town.lat, town.lng),
        refresh: revalidate,
        // A cache hit or an older batch from failover must never acquire
        // a new native observation timestamp.
        onAccepted: (value) {
          if (value != null &&
              callback != null &&
              generation == _requestGeneration &&
              widgetGeneration == _widgetGeneration) {
            unawaited(callback(code, value));
          }
        },
      );
      if (generation != _requestGeneration) return;
      _failure = result.failureOrNull;
      final value = result.valueOrNull;
      _setObservation(code, value);
      if (value != null) {
        unawaited(_logRealtime(code, gps, value));
      }
    }
    final station = _weather?.id;
    if (station != null && (refresh || _stationTrend == null)) {
      unawaited(_loadStationTrend(generation, code, station, refresh: refresh));
    }
    if (!_loading) return;

    final nextForecast = await forecastFuture;
    final nextRain = await rainFuture;
    if (generation != _requestGeneration) return;
    if (nextForecast != null) {
      _forecastFailure = nextForecast.failureOrNull;
      _forecast = nextForecast.valueOrNull;
    }
    if (nextRain != null) {
      _hourTrendFailure = nextRain.failureOrNull;
      _hourTrend = nextRain.valueOrNull;
    }
    _loading = false;
    notifyListeners();
  }

  void _setObservation(String code, WeatherRealtime? value) {
    _weather = value;
    _weatherCode = value == null ? null : code;
    _stationTrend = value == null ? null : _trends.read(value.id);
    _stationTrendCode = _stationTrend == null ? null : code;
  }

  /// Keep the 24h trend off the critical path. A station may lack a trend.
  Future<void> _loadStationTrend(
    int generation,
    String code,
    String stationId, {
    required bool refresh,
  }) async {
    Result<WeatherTrend> result;
    try {
      result = await _trends.fetch(stationId, () async {
        final result = await _repository.trend(stationId, range: '24h');
        final trend = result.valueOrNull;
        if (trend != null && (trend.id != stationId || trend.range != '24h')) {
          return const Err(DecodeFailure('Unexpected station or trend range'));
        }
        return result;
      }, refresh: refresh);
    } on UnimplementedError {
      return;
    } on NoSuchMethodError {
      return;
    }
    if (generation != _requestGeneration) return;
    final next = result.valueOrNull;
    final nextCode = next == null ? null : code;
    if (_stationTrend == next && _stationTrendCode == nextCode) return;
    _stationTrend = next;
    _stationTrendCode = nextCode;
    notifyListeners();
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
    _invalidate();
    _binding?.removeObserver(this);
    _servers?.removeListener(_syncServer);
    _regions.removeListener(_sync);
    super.dispose();
  }
}
