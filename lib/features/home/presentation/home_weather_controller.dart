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
import 'package:dpip/core/network/api_exception.dart';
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

typedef _ObservationKey = (Town, bool);
typedef _ObservationRequest = Future<Result<WeatherRealtime?>>;

typedef RealtimeWeatherLoadedCallback = Future<void> Function(
  String regionCode,
  WeatherRealtime weather,
);

typedef RealtimeWeatherReservation =
    Future<RealtimeWeatherLoadedCallback?> Function(
      String source,
      RealtimeWeatherLoadedCallback publish,
    );

typedef _Publication = ({
  _ObservationRequest? operation,
  RealtimeWeatherReservation? reserve,
  _ObservationRequest? confirmation,
});

/// The platform could not take delivery (for example, no calibrated time).
/// Keep the observation visible and retry with a new ticket on the next visit.
final class WidgetPublicationDeferred implements Exception {
  const WidgetPublicationDeferred();
}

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
    this.calibratedNow,
    this._binding,
    this._waitForCatalog,
    RealtimeWeatherReservation? reservePublication,
    RealtimeWeatherReservation Function()? reservationForRequest,
    this.gpsFix,
    this.onRealtimeLoaded,
  }) : assert(reservePublication == null || reservationForRequest == null),
       _reservationForRequest =
           reservationForRequest ??
           (reservePublication == null ? null : () => reservePublication),
       _core = _servers?.core {
    late final clock = SystemElapsed();
    final now = elapsed ?? () => clock.elapsed;
    // ExpTech checks realtime every minute, updates the forecast every 15
    // minutes and samples station trends hourly. Keep the minute-bucket rain
    // product short too. These are reuse windows, never polling intervals.
    _observations = HomeWeatherCache(
      now,
      const Duration(minutes: 1),
      nullMeansAbsent: true,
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

  final DateTime? Function()? calibratedNow;
  final WidgetsBinding? _binding;
  final Future<void> Function()? _waitForCatalog;
  final RegionSelection? _servers;
  CoreRegion? _core;

  // Town includes the code and centroid. The Widget source is another input
  // to observation publication. None of these HTTP requests uses the locale.
  late final HomeWeatherCache<_ObservationKey, WeatherRealtime?> _observations;
  late final HomeWeatherCache<String, WeatherForecast> _forecasts;
  late final HomeWeatherCache<String, RainHourTrend> _rain;
  // Home requests only range=24h, keyed by resolved station, not township.
  late final HomeWeatherCache<String, WeatherTrend> _trends;
  Future<void>? _refreshing;
  int? _coldLoad;
  _ObservationKey? _reserving;
  Timer? _expiry;
  bool _disposed = false;
  bool _needsResume = false;
  // One marker per selectable source. The shared Future identifies the exact
  // accepted operation, even when two responses contain the same observation.
  final _unpublished = <_ObservationKey, _Publication>{};
  final _beforeCalibration = <_ObservationKey>{};
  // A full refresh requests the 24h series after resolving the station. A
  // returning subscriber inherits that obligation, including any station
  // request already joined. Entries only belong to selectable sources.
  final _stationRefresh = <_ObservationKey, String?>{};

  @visibleForTesting
  int get pendingRequestCount =>
      _observations.pendingCount +
      _forecasts.pendingCount +
      _rain.pendingCount +
      _trends.pendingCount;

  /// Capture before a Widget publisher waits for clock calibration.
  bool Function() publicationGuard() {
    final generation = _requestGeneration;
    return () => generation == _requestGeneration;
  }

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
    _needsResume = true;
    _clearDisplay();
  }

  /// A shell recreated after sleep missed RefreshOnAppear's resume signal.
  void refreshIfInvalidated() {
    if (_needsResume) unawaited(refresh());
  }

  bool get _asleep =>
      _binding?.lifecycleState == AppLifecycleState.paused ||
      _binding?.lifecycleState == AppLifecycleState.hidden;

  void _invalidate() {
    _requestGeneration++;
    _reserving = null;
    _expiry?.cancel();
    _unpublished.clear();
    _beforeCalibration.clear();
    _stationRefresh.clear();
    _refreshing = null;
    _observations.clear();
    _forecasts.clear();
    _rain.clear();
    _trends.clear();
  }

  void _syncServer() {
    if (_core == _servers?.core) return;
    _core = _servers?.core;
    _unpublished.clear();
    _beforeCalibration.clear();
    _stationRefresh.clear();
    // The Core regions collect independent batches. Rain is a separate host.
    _observations.clear();
    _forecasts.clear();
    _trends.clear();
    _hasSyncedRegion = false;
    _sync();
  }

  bool _hasSyncedRegion = false;

  /// Stateless callbacks can be reused. Native writers also keep ordering
  /// information scoped to one HTTP operation, shared by its subscribers.
  final RealtimeWeatherReservation Function()? _reservationForRequest;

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
  Failure? _trendFailure;
  String? _loadedCode;
  int _requestGeneration = 0;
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
      _reservationForRequest != null || onRealtimeLoaded != null;

  bool _widgetTap = false;

  /// A Widget deep link is an explicit refresh even for a warm destination.
  /// RegionStore notifies synchronously. Issue exactly one request whether the
  /// tap changes the town, only the source, or neither.
  bool selectFromWidget(WidgetLocationLink request) {
    if (_disposed) return false;
    final before = _requestGeneration;
    _widgetTap = true;
    try {
      if (!request.select(_regions, _directory)) return false;
    } finally {
      _widgetTap = false;
    }
    if (_requestGeneration == before) {
      refreshOnAppear();
    }
    return true;
  }

  /// A link may reach the retained page on the very frame that built the
  /// controller. Only a full cold load already revalidates all three feeds.
  void refreshOnAppear() {
    if (_loading && _coldLoad == _requestGeneration) return;
    unawaited(refresh());
  }

  /// Re-fetches the current area even though it has not changed — the
  /// pull-to-refresh / tab-reappear entry point.
  Future<void> refresh() {
    if (_disposed || _asleep) return Future.value();
    final town = _directory.byCode(areaCode);
    if (town == null) return Future.value();
    final pending = _refreshing;
    if (pending != null) return pending;
    // Claim the refresh before notifying any synchronous listener.
    final operation = Completer<void>();
    _refreshing = operation.future;
    operation.complete(
      _load(town, refresh: true).whenComplete(() {
        if (identical(_refreshing, operation.future)) _refreshing = null;
      }),
    );
    return operation.future;
  }

  void _sync() {
    // A removed source must not refill itself after it is added back. The
    // township products are shared while either source still names the town.
    bool retired(String code) =>
        code != _regions.currentCode && !_regions.savedCodes.contains(code);
    bool remove(_ObservationKey key) => !hasWidgetPublication
        ? retired(key.$1.code)
        : key.$2
        ? key.$1.code != _regions.currentCode
        : !_regions.savedCodes.contains(key.$1.code);
    _observations.removeWhere(remove);
    _unpublished.removeWhere((key, _) => remove(key));
    _beforeCalibration.removeWhere(remove);
    _stationRefresh.removeWhere((key, _) => !_observations.pending(key));
    _forecasts.removeWhere(retired);
    _rain.removeWhere(retired);
    final code = areaCode;

    // A township reading can stay visible in Home across a source change.
    // An in-flight request cannot publish it for a different widget source.
    final current = _regions.selected is CurrentArea;
    final sourceChanged = current != _wasCurrent;
    _wasCurrent = current;
    if (_asleep) {
      _needsResume = true;
      _loadedCode = code;
      return;
    }
    final sameTown = _hasSyncedRegion && code == _loadedCode;
    if (hasWidgetPublication && (!sameTown || sourceChanged)) {
      // A warm observation in transport can still serve the display. Its
      // original publication ticket dies with the selection generation.
      // A cold visit, a pending reservation or a different same-town source
      // needs a new ticket and cannot attach to the old operation.
      _observations.detachWhere(
        (key) =>
            key == _reserving ||
            _observations.peek(key) == null ||
            (key.$1.code == code && key.$2 != current),
      );
      _reserving = null;
    }
    if (sameTown) {
      // Both reserved and callback-only publication need a fresh observation
      // for the selected source. Preserve the other widget snapshots.
      if (sourceChanged && hasWidgetPublication) {
        _refreshing = null;
        final town = _directory.byCode(code);
        if (town != null) {
          unawaited(
            _widgetTap ? refresh() : _load(town, refreshObservation: true),
          );
        }
      }
      return;
    }

    _hasSyncedRegion = true;
    _loadedCode = code;
    _refreshing = null;

    final town = code == null ? null : _directory.byCode(code);
    if (town == null || code == null) {
      _requestGeneration++;
      _clearDisplay();
      return;
    }
    unawaited(_widgetTap ? refresh() : _load(town));
  }

  void _clearDisplay() {
    _expiry?.cancel();
    _setObservation(null, null);
    _forecast = null;
    _hourTrend = null;
    _loading = false;
    _failure = null;
    _forecastFailure = null;
    _hourTrendFailure = null;
    notifyListeners();
  }

  Future<void> _load(
    Town town, {
    bool refresh = false,
    bool refreshObservation = false,
  }) async {
    _needsResume = false;
    final generation = ++_requestGeneration;
    final code = town.code;
    final key = (town, hasWidgetPublication && _wasCurrent);
    // Validity and progress are independent. Even a synchronous hit must
    // subscribe to an applicable replacement, including the station series.
    final observation = _observations.read(key);
    _setObservation(code, observation);
    _forecast = _forecasts.read(code);
    _hourTrend = _rain.read(code);
    final forceObservation =
        refresh ||
        refreshObservation ||
        (_unpublished.containsKey(key) && !_observations.pending(key));
    final observe =
        forceObservation || observation == null || _observations.pending(key);
    final forecast = refresh || _forecast == null || _forecasts.pending(code);
    final rain = refresh || _hourTrend == null || _rain.pending(code);
    if (!refresh &&
        observation == null &&
        _forecast == null &&
        _hourTrend == null) {
      _coldLoad = generation;
    }
    _loading = observe || forecast || rain;
    _failure = observe ? null : _observations.failure(key);
    _forecastFailure = forecast ? null : _forecasts.failure(code);
    _hourTrendFailure = rain ? null : _rain.failure(code);
    _expiry?.cancel();
    notifyListeners();
    if (generation != _requestGeneration) return;

    final work = <Future<void>>[];
    if (forecast) {
      work.add(
        _forecasts
            .fetch(
              code,
              () => _request(() => _repository.forecast(code)),
              refresh: refresh,
            )
            .then((result) {
              if (generation != _requestGeneration) return;
              _forecastFailure = _problem(result);
              _forecast = _forecasts.read(code);
              _watchExpiry(key);
              notifyListeners();
            }),
      );
    }
    if (rain) {
      work.add(
        _rain
            .fetch(
              code,
              () => _request(() => _hourTrendRepository.hourTrend(code)),
              refresh: refresh,
            )
            .then((result) {
              if (generation != _requestGeneration) return;
              _hourTrendFailure = _problem(result);
              _hourTrend = _rain.read(code);
              _watchExpiry(key);
              notifyListeners();
            }),
      );
    }
    if (observe) {
      final station = observation?.id;
      final joining = station != null && _trends.pending(station);
      if (joining) _followStation(generation, key, refresh: false);
      if (refresh) {
        _stationRefresh[key] = joining ? station : null;
      } else if (forceObservation || !_observations.pending(key)) {
        _stationRefresh.remove(key);
      }
      work.add(
        _loadObservation(
          generation,
          key,
          forceObservation,
          _stationRefresh.containsKey(key),
          joining ? station : _stationRefresh[key],
        ),
      );
    } else {
      _followStation(generation, key, refresh: false);
    }
    _watchExpiry(key);
    if (work.isEmpty) return;
    await Future.wait(work);
    if (generation != _requestGeneration) return;
    _loading = false;
    _watchExpiry(key);
    notifyListeners();
  }

  // The repositories normally fold transport and decode exceptions into Err.
  // Attach a handler at dispatch, even if another product or reservation stalls
  // and this generation is abandoned before its caller can await it.
  Future<Result<T>> _request<T>(Future<Result<T>> Function() send) async {
    try {
      return await send();
    } catch (error, stack) {
      Log.handle(error, stack, 'Home weather request');
      return Err(mapException(error));
    }
  }

  Failure? _problem<T>(Result<T> result) => switch (result) {
    Err(:final failure) => failure,
    Ok(:final stale) => stale?.failure,
  };

  Future<void> _loadObservation(
    int generation,
    _ObservationKey key,
    bool force,
    bool refresh,
    String? joinedStation,
  ) async {
    final (town, current) = key;
    final code = town.code;
    final other = (town, !current);
    final previous = _observations.peek(key);
    final peer = _observations.peek(other);
    void retirePeer() {
      _observations.removeWhere((candidate) => candidate == other);
      _unpublished.remove(other);
      _beforeCalibration.remove(other);
    }

    Future<GpsFix?>? gps;
    var callback = onRealtimeLoaded;
    WeatherRealtime? regressing;
    var uncalibrated = false;
    final joining = !force && _observations.pending(key);
    final reserve = joining ? null : _reservationForRequest?.call();
    late final _ObservationRequest operation;
    operation = _observations.fetch(
      key,
      () => _request(() async {
        // Take ownership and capture both comparison values before the first
        // await. A delayed reservation may cross either entry's deadline.
        final publish = callback;
        if (reserve != null && publish != null) {
          _reserving = key;
          callback = await _reserve(
            key,
            reserve,
            publish,
            beforeRequest: generation,
          );
          if (generation != _requestGeneration) {
            return const Err(UnexpectedFailure('Superseded Widget ticket'));
          }
          _reserving = null;
        }
        gps = _debugFix();
        final response = await _repository.realtime(town.lat, town.lng);
        final value = response.valueOrNull;
        if (value == null || _problem(response) != null) return response;
        if (value.time > 253402300799) {
          return const Err(DecodeFailure('Invalid weather observation time'));
        }
        // Uptime can stop during sleep. Never reject a new batch simply
        // because the last calibration lags behind it. Once calibrated, a
        // spurious future timestamp must not fence a valid replacement.
        final now = calibratedNow?.call();
        final latest = now == null
            ? null
            : now.millisecondsSinceEpoch ~/ 1000 + 120;
        uncalibrated = now == null;
        for (final (source, prior) in [(key, previous), (other, peer)]) {
          if (prior == null ||
              prior.id != value.id ||
              prior.time <= value.time) {
            continue;
          }
          if (_beforeCalibration.contains(source) &&
              latest != null &&
              prior.time > latest &&
              value.time <= latest) {
            continue;
          }
          regressing = value;
          return const Err(UnexpectedFailure('Regressing station observation'));
        }
        return response;
      }),
      refresh: force,
      onAbsent: () {
        _unpublished.remove(key);
        _beforeCalibration.remove(key);
        retirePeer();
      },
      onAccepted: (value) {
        if (value == null) return;
        if (uncalibrated) {
          _beforeCalibration.add(key);
        } else {
          _beforeCalibration.remove(key);
        }
        if (peer != null && peer != value) {
          retirePeer();
        }
        // Only the cache knows which direct response it committed. An Ok
        // alone can also be stale, detached, evicted or superseded.
        if (onRealtimeLoaded != null) {
          _unpublished[key] = (
            operation: operation,
            // Never create the first native order after HTTP if catalog
            // synchronization or the original reservation failed.
            reserve: callback == null ? null : reserve,
            confirmation: null,
          );
        }
      },
    );
    final result = await operation;
    if (generation != _requestGeneration) return;
    _stationRefresh.remove(key);
    // Only one subscriber still owns the selection. A returning subscriber
    // can use the response but never the original subscriber's native ticket.
    final direct = result.valueOrNull;
    final pending = _unpublished[key];
    if (direct != null &&
        pending != null &&
        identical(pending.operation, operation) &&
        (_reservationForRequest == null || pending.reserve != null)) {
      unawaited(
        _publish(
          generation,
          key,
          operation,
          direct,
          callback,
          handoff: joining ? pending.reserve : null,
        ),
      );
    }
    // A live Current Location acquisition also fences older location moves.
    // Keep this limited to the original, still-current request and its ticket.
    // Never transfer this exception or offer the retained display value.
    final acquisition = regressing;
    if (current && acquisition != null) {
      // A location confirmation must not acknowledge a newer observation
      // whose delivery failed or was superseded before admission.
      _unpublished[key] = (
        operation: pending?.operation,
        reserve: pending?.reserve,
        confirmation: operation,
      );
      unawaited(_publish(generation, key, operation, acquisition, callback));
    }
    // A reservation or publisher can synchronously change the selection.
    if (generation != _requestGeneration) return;
    _failure = _problem(result);
    final value = _observations.read(key);
    _setObservation(code, value);
    if (value != null) {
      if (_failure == null) unawaited(_logRealtime(code, gps, value));
      if (joinedStation != value.id) {
        _followStation(generation, key, refresh: refresh && _failure == null);
      }
    }
    _watchExpiry(key);
    notifyListeners();
  }

  Future<GpsFix?> _debugFix() async {
    try {
      return await gpsFix?.call();
    } catch (error, stack) {
      Log.handle(error, stack, 'Home weather debug fix');
      return null;
    }
  }

  Future<RealtimeWeatherLoadedCallback?> _reserve(
    _ObservationKey key,
    RealtimeWeatherReservation reserve,
    RealtimeWeatherLoadedCallback publish, {
    int? beforeRequest,
  }) async {
    try {
      final wait = _waitForCatalog;
      if (beforeRequest != null && !key.$2 && wait != null) {
        // Replacing the selected saved town synchronously notifies both
        // listeners. Let the catalog listener enqueue its write first.
        await Future<void>.microtask(wait).timeout(const Duration(seconds: 1));
        if (beforeRequest != _requestGeneration) return null;
      }
      return await reserve(
        key.$2 ? 'current-location' : 'region:${key.$1.code}',
        publish,
      );
    } catch (error, stack) {
      Log.handle(error, stack, 'Home Widget reservation');
      return null;
    }
  }

  Future<void> _publish(
    int generation,
    _ObservationKey key,
    _ObservationRequest operation,
    WeatherRealtime value,
    RealtimeWeatherLoadedCallback? callback, {
    RealtimeWeatherReservation? handoff,
  }) async {
    // Source changes, explicit refreshes, sleep and disposal all advance
    // this generation, including a round trip back to the same source.
    bool ownsSelection() =>
        generation == _requestGeneration &&
        _directory.byCode(areaCode) == key.$1 &&
        (_regions.selected is CurrentArea) == key.$2 &&
        (handoff == null ||
            (identical(_unpublished[key]?.operation, operation) &&
                identical(_observations.peek(key), value)));

    if (callback == null || !ownsSelection()) return;
    if (handoff != null) {
      callback = await _reserve(key, handoff, callback);
      if (callback == null || !ownsSelection()) return;
    }
    try {
      await callback(key.$1.code, value);
      // Delivery can finish after a switch. Acknowledge this operation only,
      // never a newer observation that still needs a retry.
      final pending = _unpublished[key];
      if (pending == null) return;
      final delivered = identical(pending.operation, operation);
      final confirmed = identical(pending.confirmation, operation);
      if (!delivered && !confirmed) return;
      if (delivered && pending.confirmation != null) {
        _unpublished[key] = (
          operation: null,
          reserve: null,
          confirmation: pending.confirmation,
        );
      } else if (confirmed && pending.operation != null) {
        _unpublished[key] = (
          operation: pending.operation,
          reserve: pending.reserve,
          confirmation: null,
        );
      } else {
        _unpublished.remove(key);
      }
    } on WidgetPublicationDeferred {
      // The visible weather is still valid. Keep the retry marker.
    } catch (error, stack) {
      Log.handle(error, stack, 'Home Widget publication');
    }
  }

  void _setObservation(String? code, WeatherRealtime? value) {
    _weather = value;
    _weatherCode = value == null ? null : code;
    _stationTrend = value == null ? null : _trends.read(value.id);
    _trendFailure = value == null ? null : _trends.failure(value.id);
    _stationTrendCode = _stationTrend == null ? null : code;
  }

  void _followStation(
    int generation,
    _ObservationKey key, {
    required bool refresh,
  }) {
    final id = _weather?.id;
    if (id == null ||
        !refresh && _stationTrend != null && !_trends.pending(id)) {
      return;
    }
    unawaited(_loadStationTrend(generation, key, id));
  }

  /// Keep the 24h trend off the critical path. A station may lack a trend.
  Future<void> _loadStationTrend(
    int generation,
    _ObservationKey key,
    String stationId,
  ) async {
    final result = await _trends.fetch(
      stationId,
      () => _request(() async {
        final Result<WeatherTrend> result;
        try {
          result = await _repository.trend(stationId, range: '24h');
        } on UnimplementedError {
          return const Err(NoDataFailure('Station trend unavailable'));
        } on NoSuchMethodError {
          return const Err(NoDataFailure('Station trend unavailable'));
        }
        final trend = result.valueOrNull;
        if (trend != null && (trend.id != stationId || trend.range != '24h')) {
          return const Err(DecodeFailure('Unexpected station or trend range'));
        }
        return result;
      }),
      // The station may only become known after a Widget destination
      // resolves. Its ongoing 24h request already revalidates this feed.
      refresh: false,
    );
    if (generation != _requestGeneration || _weather?.id != stationId) return;
    _trendFailure = _problem(result);
    final next = _trends.read(stationId);
    final changed = _stationTrend != next;
    _stationTrend = next;
    _stationTrendCode = next == null ? null : key.$1.code;
    final expired = _watchExpiry(key);
    if (changed || expired) notifyListeners();
  }

  // TTLs are reuse windows, not polling intervals. While revalidating or
  // showing a retained value after failure, wake only at the next deadline.
  bool _watchExpiry(_ObservationKey key) {
    _expiry?.cancel();
    var expired = false;
    final code = key.$1.code;
    final station = _weather?.id;
    Duration? wake;
    void watch(Duration remaining, void Function() expire) {
      if (remaining <= Duration.zero) {
        expired = true;
        expire();
      } else if (wake == null || remaining < wake!) {
        wake = remaining;
      }
    }

    if (_weather != null && (_observations.pending(key) || _failure != null)) {
      watch(_observations.remaining(key), () => _setObservation(null, null));
    }
    if (_forecast != null &&
        (_forecasts.pending(code) || _forecastFailure != null)) {
      watch(_forecasts.remaining(code), () => _forecast = null);
    }
    if (_hourTrend != null &&
        (_rain.pending(code) || _hourTrendFailure != null)) {
      watch(_rain.remaining(code), () => _hourTrend = null);
    }
    if (station != null &&
        _stationTrend != null &&
        (_trendFailure != null || _trends.pending(station))) {
      watch(_trends.remaining(station), () {
        _stationTrend = null;
        _stationTrendCode = null;
      });
    }
    final delay = wake;
    if (delay != null) {
      _expiry = Timer(delay, () {
        if (_watchExpiry(key)) notifyListeners();
      });
    }
    return expired;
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
    _disposed = true;
    _invalidate();
    _binding?.removeObserver(this);
    _servers?.removeListener(_syncServer);
    _regions.removeListener(_sync);
    super.dispose();
  }
}
