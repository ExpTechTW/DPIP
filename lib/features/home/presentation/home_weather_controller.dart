/// Loads the home header's realtime weather, the township 24h forecast, and the
/// next-hour rain trend.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/home/presentation/home_weather_feeds.dart';
import 'package:dpip/features/home/presentation/home_widget_publication.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend_repository.dart';
import 'package:dpip/shared/navigation/widget_location_link.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;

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
    RealtimeWeatherReservation Function(Future<void>)? reservationForRequest,
    this.gpsFix,
    this.onRealtimeLoaded,
  }) : assert(reservePublication == null || reservationForRequest == null),
       _reservationForRequest =
           reservationForRequest ??
           (reservePublication == null ? null : (_) => reservePublication),
       _core = _servers?.core {
    late final clock = SystemElapsed();
    final now = _elapsed = elapsed ?? () => clock.elapsed;
    _feeds = HomeWeatherFeeds(now);
    _binding?.addObserver(this);
    _servers?.addListener(_syncServer);
    _regions.addListener(_sync);
    _sync();
  }

  late final Duration Function() _elapsed;
  final MeteorWeatherRepository _repository;
  final RainHourTrendRepository _hourTrendRepository;
  final RegionStore _regions;
  final TownDirectory _directory;

  final DateTime? Function()? calibratedNow;
  final WidgetsBinding? _binding;
  final Future<void> Function()? _waitForCatalog;
  final RegionSelection? _servers;
  CoreRegion? _core;

  late final HomeWeatherFeeds _feeds;
  Future<void>? _refreshing;
  int? _coldLoad;
  final _publications = WidgetPublicationLedger();
  Timer? _expiry;
  bool _disposed = false;
  bool _needsResume = false;
  final _beforeCalibration = <HomeObservationKey>{};
  // A full refresh requests the 24h series after resolving the station. A
  // returning subscriber inherits that obligation, including any station
  // request already joined. Entries only belong to selectable sources.
  final _stationRefresh = <HomeObservationKey, String?>{};

  @visibleForTesting
  int get pendingRequestCount => _feeds.pendingCount;

  /// Capture before a Widget publisher waits for clock calibration.
  bool Function() publicationGuard() {
    final generation = _requestGeneration;
    final town = _directory.byCode(areaCode);
    final key = town == null ? null : (town, _wasCurrent);
    final acquisition = _publications[key];
    final offer = acquisition?.offer;
    return () =>
        generation == _requestGeneration &&
        (offer == null ||
            (key != null &&
                _publications.owns(key, acquisition) &&
                _fresh(key, offer)));
  }

  @visibleForTesting
  int get activeAcquisitionCount => _publications.activeCount;

  @visibleForTesting
  int get pendingDeliveryCount => _publications.undeliveredCount;

  bool _fresh(HomeObservationKey key, WidgetOffer offer) =>
      _elapsed() < offer.until &&
      (offer.purpose == WidgetOfferPurpose.location ||
          identical(_feeds.observations.peek(key), offer.actual));

  void _forget(HomeObservationKey key) {
    _publications.forgive(key);
    _beforeCalibration.remove(key);
  }

  @visibleForTesting
  int get cachedEntryCount => _feeds.length;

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
    _publications.clear();
    _expiry?.cancel();
    _beforeCalibration.clear();
    _stationRefresh.clear();
    _refreshing = null;
    _feeds.clear();
  }

  void _syncServer() {
    if (_core == _servers?.core) return;
    _core = _servers?.core;
    _publications.clear();
    _beforeCalibration.clear();
    _stationRefresh.clear();
    // The Core regions collect independent batches. Rain is a separate host.
    _feeds.observations.clear();
    _feeds.forecasts.clear();
    _feeds.trends.clear();
    _hasSyncedRegion = false;
    _sync();
  }

  bool _hasSyncedRegion = false;

  /// Stateless callbacks can be reused. Native writers also keep ordering
  /// information scoped to one HTTP operation, shared by its subscribers.
  final RealtimeWeatherReservation Function(Future<void>)?
  _reservationForRequest;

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
    bool remove(HomeObservationKey key) => !hasWidgetPublication
        ? retired(key.$1.code)
        : key.$2
        ? key.$1.code != _regions.currentCode
        : !_regions.savedCodes.contains(key.$1.code);
    _feeds.observations.removeWhere(remove);
    _publications.retireWhere(remove);
    _beforeCalibration.removeWhere(remove);
    _stationRefresh.removeWhere((key, _) => !_feeds.observations.pending(key));
    _feeds.forecasts.removeWhere(retired);
    _feeds.rain.removeWhere(retired);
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
      _feeds.observations.detachWhere((key) {
        final acquisition = _publications[key];
        if (acquisition == null) return true;
        if (acquisition.shareable &&
            (key.$1.code != code || key.$2 == current)) {
          return false;
        }
        // Changing Widget source in the same town revokes this HTTP operation.
        // A detour through nationwide must not hide a missed confirmation.
        if (key.$2 && _feeds.observations.peek(key) != null) {
          _publications.owe(key, WidgetOfferPurpose.location, acquisition.id);
        }
        _publications.release(key, acquisition);
        return true;
      });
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
    final observation = _feeds.observations.read(key);
    _setObservation(code, observation);
    _forecast = _feeds.forecasts.read(code);
    _hourTrend = _feeds.rain.read(code);
    final forceObservation =
        refresh ||
        refreshObservation ||
        (!_feeds.observations.pending(key) && _publications.owes(key));
    final observe =
        forceObservation ||
        observation == null ||
        _feeds.observations.pending(key);
    final forecast =
        refresh || _forecast == null || _feeds.forecasts.pending(code);
    final rain = refresh || _hourTrend == null || _feeds.rain.pending(code);
    if (!refresh &&
        observation == null &&
        _forecast == null &&
        _hourTrend == null) {
      _coldLoad = generation;
    }
    _loading = observe || forecast || rain;
    _failure = observe ? null : _feeds.observations.failure(key);
    _forecastFailure = forecast ? null : _feeds.forecasts.failure(code);
    _hourTrendFailure = rain ? null : _feeds.rain.failure(code);
    _expiry?.cancel();
    notifyListeners();
    if (generation != _requestGeneration) return;

    final work = <Future<void>>[];
    if (forecast) {
      work.add(_loadForecast(generation, key, refresh: refresh));
    }
    if (generation != _requestGeneration) return;
    if (rain) {
      work.add(_loadRain(generation, key, refresh: refresh));
    }
    if (generation != _requestGeneration) return;
    if (observe) {
      final station = observation?.id;
      final joining = station != null && _feeds.trends.pending(station);
      if (joining) _followStation(generation, key, refresh: false);
      if (generation != _requestGeneration) return;
      if (refresh || (joining && _stationRefresh.containsKey(key))) {
        _stationRefresh[key] = joining ? station : null;
      } else if (forceObservation || !_feeds.observations.pending(key)) {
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
    if (generation != _requestGeneration) return;
    _watchExpiry(key);
    if (work.isEmpty) return;
    await Future.wait(work);
    if (generation != _requestGeneration) return;
    _loading = false;
    _watchExpiry(key);
    notifyListeners();
  }

  Future<void> _loadForecast(
    int generation,
    HomeObservationKey key, {
    required bool refresh,
  }) {
    final code = key.$1.code;
    return _feeds.forecasts
        .fetch(
          code,
          () => guardWeatherRequest(() => _repository.forecast(code)),
          validate: checkForecastTime,
          refresh: refresh,
        )
        .then((result) {
          if (generation != _requestGeneration) return;
          _forecastFailure = weatherProblem(result);
          _forecast = _feeds.forecasts.read(code);
          _watchExpiry(key);
          notifyListeners();
        });
  }

  Future<void> _loadRain(
    int generation,
    HomeObservationKey key, {
    required bool refresh,
  }) {
    final code = key.$1.code;
    return _feeds.rain
        .fetch(
          code,
          () => guardWeatherRequest(() => _hourTrendRepository.hourTrend(code)),
          refresh: refresh,
        )
        .then((result) {
          if (generation != _requestGeneration) return;
          _hourTrendFailure = weatherProblem(result);
          _hourTrend = _feeds.rain.read(code);
          _watchExpiry(key);
          notifyListeners();
        });
  }

  Future<void> _loadObservation(
    int generation,
    HomeObservationKey key,
    bool force,
    bool refresh,
    String? joinedStation,
  ) async {
    final (town, current) = key;
    final code = town.code;
    final other = (town, !current);
    final previous = _feeds.observations.peek(key);

    final active = _publications[key];
    final joining =
        !force && active != null && _feeds.observations.pending(key);
    final acquisition = joining
        ? active
        : WidgetAcquisition(
            generation,
            onRealtimeLoaded,
            _feeds.observations.peek(other),
          );
    if (!joining) {
      if (active != null) _publications.release(key, active);
      _publications[key] = acquisition;
    }
    acquisition.subscriber = generation;

    Future<GpsFix?>? gps;
    var provisional = false;
    final result = await _feeds.observations.fetch(
      key,
      () => guardWeatherRequest(() async {
        final reserve = acquisition.reserve = _reservationForRequest?.call(
          acquisition.released.future,
        );
        final publish = acquisition.publish;
        if (reserve != null && publish != null) {
          acquisition.publish = await _reserve(
            key,
            reserve,
            publish,
            beforeRequest: generation,
          );
          if (generation != _requestGeneration) {
            return const Err(UnexpectedFailure('Superseded Widget ticket'));
          }
        }
        acquisition.shareable = previous != null;
        gps = _debugFix();
        return _repository.realtime(town.lat, town.lng);
      }),
      refresh: force,
      validate: (value) {
        if (value == null) return null;
        final invalid = checkObservationTime(value);
        if (invalid != null) return invalid;
        // A repeated provisional batch (including a 304) remains repairable.
        // A lagging clock alone cannot disqualify a newly observed timestamp.
        final now = calibratedNow?.call();
        final latest = now == null
            ? null
            : now.millisecondsSinceEpoch ~/ 1000 + 120;
        provisional = latest == null;
        for (final (source, prior) in [
          (key, previous),
          (other, acquisition.peer),
        ]) {
          if (prior == null || prior.id != value.id) continue;
          final suspect =
              _beforeCalibration.contains(source) &&
              latest != null &&
              prior.time > latest;
          if (suspect && prior.time == value.time) provisional = true;
          if (prior.time <= value.time || (suspect && value.time <= latest)) {
            continue;
          }
          if (current) {
            _offer(
              key,
              acquisition,
              WidgetOfferPurpose.location,
              value,
              source,
            );
          }
          return const UnexpectedFailure('Regressing station observation');
        }
        return null;
      },
      onAbsent: () {
        _forget(key);
        _retire(other);
      },
      onAccepted: (value) {
        if (value == null) return;
        if (provisional) {
          _beforeCalibration.add(key);
        } else {
          _beforeCalibration.remove(key);
        }
        final peer = acquisition.peer;
        if (peer != null && peer != value) _retire(other);
        _offer(key, acquisition, WidgetOfferPurpose.observation, value, key);
      },
    );

    // The cache has already classified the response under its ownership
    // check. Only the final subscriber can spend or relinquish the order.
    if (acquisition.subscriber != generation) return;
    if (!_publications.owns(key, acquisition)) return;
    _stationRefresh.remove(key);
    if (generation != _requestGeneration) {
      _publications.release(key, acquisition);
      return;
    }
    final candidate = acquisition.offer;
    if (candidate == null || acquisition.publish == null) {
      _publications.release(key, acquisition);
    } else {
      unawaited(
        _publish(
          generation,
          key,
          acquisition,
          candidate,
          handoff: joining,
        ).whenComplete(() => _publications.release(key, acquisition)),
      );
    }
    // A reservation or publisher can synchronously change the selection.
    if (generation != _requestGeneration) return;
    _failure = weatherProblem(result);
    final value = _feeds.observations.read(key);
    _setObservation(code, value);
    if (value != null) {
      if (_failure == null) unawaited(logHomeObservation(code, gps, value));
      if (joinedStation != value.id) {
        _followStation(generation, key, refresh: refresh && _failure == null);
      }
    }
    if (generation != _requestGeneration) return;
    _watchExpiry(key);
    notifyListeners();
  }

  /// Drops all that is kept for [key]: its observation, what the Widget is owed
  /// from it, and its request.
  void _retire(HomeObservationKey key) {
    _feeds.observations.removeWhere((candidate) => candidate == key);
    _forget(key);
    final retired = _publications[key];
    if (retired != null) _publications.release(key, retired);
  }

  /// Offers [actual] to the Widget from [acquisition], for as long as the
  /// observation of [reference] stays valid.
  void _offer(
    HomeObservationKey key,
    WidgetAcquisition acquisition,
    WidgetOfferPurpose purpose,
    WeatherRealtime actual,
    HomeObservationKey reference,
  ) {
    if (onRealtimeLoaded == null) return;
    _publications.owe(key, purpose, acquisition.id);
    acquisition.offer = (
      purpose: purpose,
      actual: actual,
      // Expiry during admission or calibration cancels the offer. If the
      // display already expired during HTTP, the new direct fix can still
      // confirm location for one reuse window without reviving Home data.
      until:
          _feeds.observations.expiresAt(reference) ??
          _elapsed() + HomeWeatherFeeds.observationTtl,
    );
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
    HomeObservationKey key,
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
    HomeObservationKey key,
    WidgetAcquisition acquisition,
    WidgetOffer offer, {
    required bool handoff,
  }) async {
    bool ownsSelection() =>
        generation == _requestGeneration &&
        _publications.owns(key, acquisition) &&
        _directory.byCode(areaCode) == key.$1 &&
        (_regions.selected is CurrentArea) == key.$2 &&
        _fresh(key, offer);

    var callback = acquisition.publish;
    if (callback == null || !ownsSelection()) return;
    final reserve = acquisition.reserve;
    if (handoff && reserve != null) {
      // Renew admission only when the original reservation succeeded.
      callback = await _reserve(key, reserve, onRealtimeLoaded!);
      if (callback == null || !ownsSelection()) return;
    }
    try {
      await callback(key.$1.code, offer.actual);
      _publications.settle(key, offer.purpose, acquisition.id);
    } on WidgetPublicationDeferred {
      // Keep only the obligation to fetch again on the next visit.
    } catch (error, stack) {
      Log.handle(error, stack, 'Home Widget publication');
    }
  }

  void _setObservation(String? code, WeatherRealtime? value) {
    _weather = value;
    _weatherCode = value == null ? null : code;
    _stationTrend = value == null ? null : _feeds.trends.read(value.id);
    _trendFailure = value == null ? null : _feeds.trends.failure(value.id);
    _stationTrendCode = _stationTrend == null ? null : code;
  }

  void _followStation(
    int generation,
    HomeObservationKey key, {
    required bool refresh,
  }) {
    final id = _weather?.id;
    if (id == null ||
        !refresh && _stationTrend != null && !_feeds.trends.pending(id)) {
      return;
    }
    unawaited(_loadStationTrend(generation, key, id));
  }

  /// Keep the 24h trend off the critical path. A station may lack a trend.
  Future<void> _loadStationTrend(
    int generation,
    HomeObservationKey key,
    String stationId,
  ) async {
    final result = await _feeds.trends.fetch(
      stationId,
      () => guardWeatherRequest(
        () => requestStationTrend(_repository, stationId),
      ),
      // The station may only become known after a Widget destination
      // resolves. Its ongoing 24h request already revalidates this feed.
      refresh: false,
    );
    if (generation != _requestGeneration || _weather?.id != stationId) return;
    _trendFailure = weatherProblem(result);
    final next = _feeds.trends.read(stationId);
    final changed = _stationTrend != next;
    _stationTrend = next;
    _stationTrendCode = next == null ? null : key.$1.code;
    final expired = _watchExpiry(key);
    if (changed || expired) notifyListeners();
  }

  // TTLs are reuse windows, not polling intervals. While revalidating or
  // showing a retained value after failure, wake only at the next deadline.
  bool _watchExpiry(HomeObservationKey key) {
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

    if (_weather != null &&
        (_feeds.observations.pending(key) || _failure != null)) {
      watch(
        _feeds.observations.remaining(key),
        () => _setObservation(null, null),
      );
    }
    if (_forecast != null &&
        (_feeds.forecasts.pending(code) || _forecastFailure != null)) {
      watch(_feeds.forecasts.remaining(code), () => _forecast = null);
    }
    if (_hourTrend != null &&
        (_feeds.rain.pending(code) || _hourTrendFailure != null)) {
      watch(_feeds.rain.remaining(code), () => _hourTrend = null);
    }
    if (station != null &&
        _stationTrend != null &&
        (_trendFailure != null || _feeds.trends.pending(station))) {
      watch(_feeds.trends.remaining(station), () {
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
