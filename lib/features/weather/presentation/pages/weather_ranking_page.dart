/// Weather observation ranking — rain / temp / wind / pressure / humidity.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/weather/domain/observation/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/domain/rain/meteor_rain_repository.dart';
import 'package:dpip/features/weather/domain/rain/rain_snapshot.dart';
import 'package:dpip/features/weather/presentation/widgets/ranking_time_sheet.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/rain_ranking_panel.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/temperature_ranking_panel.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/weather_metric_ranking_panel.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/weather_ranking_tab.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Joined catalogues + latest snapshots for ranking.
class _RankingData {
  const _RankingData({
    required this.weatherStations,
    required this.weather,
    required this.rainStations,
    required this.rain,
  });

  final Map<String, WeatherStation> weatherStations;
  final WeatherSnapshot weather;
  final Map<String, WeatherStation> rainStations;

  /// `null` when a picked time has no rain snapshot at or before it.
  final RainSnapshot? rain;
}

/// Tabbed station ranking under the Data hub.
class WeatherRankingPage extends StatefulWidget {
  const WeatherRankingPage({
    super.key,
    this.initialTab = WeatherRankingTab.rain,
    this.initialTempMetric = TempRankMetric.current,
  });

  final WeatherRankingTab initialTab;

  /// Which temperature figure the temperature tab opens on. The Data hub's
  /// 「溫度極值」 tile lands here with [TempRankMetric.high] instead of opening a
  /// tab of its own.
  final TempRankMetric initialTempMetric;

  @override
  State<WeatherRankingPage> createState() => _WeatherRankingPageState();
}

class _WeatherRankingPageState extends State<WeatherRankingPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late Future<Result<_RankingData>> _future;
  _RankingData? _loaded;

  /// The chosen historical snapshot, or `null` for the newest one — which is
  /// fetched through `latest()` (not pinned to a timestamp), so a refresh keeps
  /// the default list live instead of freezing it an hour back.
  int? _selectedSecond;

  /// Snapshot times each dataset can still serve, ascending. Empty until the
  /// history endpoints answer — and when they fail, which only costs the
  /// picker: the newest ranking is still worth showing.
  List<int> _weatherTimes = const [];
  List<int> _rainTimes = const [];

  /// Time of the newest weather snapshot last loaded, for the picker's
  /// 「最新」 row. Null until the first load lands.
  int? _latestWeatherTime;

  /// Snapshots already fetched for a chosen time. History snapshots are
  /// immutable and addressed by their second, so re-picking one costs nothing.
  final Map<int, WeatherSnapshot> _weatherAt = {};
  final Map<int, RainSnapshot> _rainAt = {};

  static const _order = WeatherRankingTab.values;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: _order.length,
      vsync: this,
      initialIndex: _order
          .indexOf(widget.initialTab)
          .clamp(0, _order.length - 1),
    );
    _future = _load();
    // Independent of the ranking itself: the list must not wait for a picker
    // that may never be opened.
    _loadHistory().ignore();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<Result<_RankingData>> _load({int? second}) async {
    final weatherRepo = context.read<MeteorWeatherRepository>();
    final rainRepo = context.read<MeteorRainRepository>();

    final weatherStations = await weatherRepo.stations();
    final weatherStationsErr = weatherStations.failureOrNull;
    if (weatherStationsErr != null) return Err(weatherStationsErr);

    final weather = await _weatherSnapshot(weatherRepo, second);
    final weatherErr = weather.failureOrNull;
    if (weatherErr != null) return Err(weatherErr);

    final rainStations = await rainRepo.stations();
    final rainStationsErr = rainStations.failureOrNull;
    if (rainStationsErr != null) return Err(rainStationsErr);

    final rain = await _rainSnapshot(rainRepo, second);
    final rainErr = rain.failureOrNull;
    if (rainErr != null) return Err(rainErr);

    final data = _RankingData(
      weatherStations: weatherStations.valueOrNull!,
      weather: weather.valueOrNull!,
      rainStations: rainStations.valueOrNull!,
      rain: rain.valueOrNull,
    );
    if (second == null) _latestWeatherTime = data.weather.time;
    return Ok(data);
  }

  /// The weather snapshot for [second]: `latest()` while the list is live,
  /// otherwise the newest history time at or before it.
  Future<Result<WeatherSnapshot>> _weatherSnapshot(
    MeteorWeatherRepository repo,
    int? second,
  ) async {
    if (second == null) return repo.latest();
    final cached = _weatherAt[second];
    if (cached != null) return Ok(cached);
    final resolved = _atOrBefore(_weatherTimes, second);
    // The picker only offers weather times, so this is a history that has
    // since gone away. Drawing `latest()` here would put the newest readings
    // under a past time in the app bar.
    if (resolved == null) {
      return Err(NoDataFailure('no weather snapshot at or before $second'));
    }
    final result = await repo.at(resolved);
    final snapshot = result.valueOrNull;
    if (snapshot != null) _weatherAt[second] = snapshot;
    return result;
  }

  /// The rain counterpart of [_weatherSnapshot] — rain keeps a finer history
  /// (10-minute steps), so the same chosen time usually resolves to its own
  /// nearest snapshot.
  ///
  /// `Ok(null)` when rain has nothing at or before [second]: its history
  /// failed, or it does not reach back that far. The rain tab says so; the
  /// weather tabs for that time are still good.
  Future<Result<RainSnapshot?>> _rainSnapshot(
    MeteorRainRepository repo,
    int? second,
  ) async {
    if (second == null) return repo.latest();
    final cached = _rainAt[second];
    if (cached != null) return Ok(cached);
    final resolved = _atOrBefore(_rainTimes, second);
    if (resolved == null) return const Ok(null);
    final result = await repo.at(resolved);
    final snapshot = result.valueOrNull;
    if (snapshot != null) _rainAt[second] = snapshot;
    return result;
  }

  /// The newest time in [times] at or before [second], or `null` when there
  /// is none. Never a later time: that would be a snapshot from after the
  /// one the user asked for, drawn under the time they picked.
  static int? _atOrBefore(List<int> times, int second) {
    int? best;
    for (final time in times) {
      if (time <= second && (best == null || time > best)) best = time;
    }
    return best;
  }

  /// Loads the snapshot-time lists the picker offers. Failures are logged and
  /// swallowed: the newest ranking does not depend on them, and the next
  /// refresh tries again.
  Future<void> _loadHistory() async {
    final weatherRepo = context.read<MeteorWeatherRepository>();
    final rainRepo = context.read<MeteorRainRepository>();
    final weather = await _timesFrom(weatherRepo.history());
    final rain = await _timesFrom(rainRepo.history());
    if (!mounted) return;
    setState(() {
      _weatherTimes = weather;
      _rainTimes = rain;
    });
  }

  Future<List<int>> _timesFrom(Future<Result<List<int>>> pending) async {
    try {
      final result = await pending;
      final times = result.valueOrNull;
      return times == null ? const <int>[] : (List<int>.of(times)..sort());
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'ranking history');
      return const <int>[];
    }
  }

  /// Weather drives the picker: it is the coarser of the two histories, and
  /// five of the six tabs read it. Offering rain's times when weather has none
  /// would pick seconds the weather tabs cannot draw, so no weather history
  /// means no picker.
  List<int> get _pickerTimes => _weatherTimes;

  int? get _newestTime =>
      _latestWeatherTime ??
      (_weatherTimes.isNotEmpty ? _weatherTimes.last : null);

  Future<void> _pickTime() async {
    final times = _pickerTimes;
    final newest = _newestTime;
    if (times.isEmpty || newest == null) return;
    final choice = await showRankingTimeSheet(
      context: context,
      times: times,
      latest: newest,
      selected: _selectedSecond,
    );
    if (!mounted || choice == null) return;
    final second = choice.second;
    if (second == _selectedSecond) return;
    final next = _load(second: second);
    setState(() {
      _selectedSecond = second;
      _future = next;
    });
    // The FutureBuilder owns the outcome; the error surface already shows a
    // failed pick, so awaiting here would only rethrow it into the zone.
    next.ignore();
  }

  Future<void> _reload() async {
    final next = _load(second: _selectedSecond);
    // A block, not an arrow: the assignment expression's value is the future,
    // and `setState` rejects a callback that returns one — in debug that throw
    // lands before the frame is even marked dirty, so pull-to-refresh never
    // rebuilds.
    setState(() {
      _future = next;
    });
    await Future.wait([next, _loadHistory()]);
  }

  Widget _tabsFor(_RankingData value) => TabBarView(
    controller: _tabs,
    children: [
      for (final tab in WeatherRankingTab.values) _panelFor(tab, value),
    ],
  );

  Widget _panelFor(WeatherRankingTab tab, _RankingData value) => switch (tab) {
    WeatherRankingTab.rain => RainRankingPanel(
      stations: value.rainStations,
      snapshot: value.rain,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
    WeatherRankingTab.temperature => TemperatureRankingPanel(
      stations: value.weatherStations,
      snapshot: value.weather,
      initialMetric: widget.initialTempMetric,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
    WeatherRankingTab.wind => WeatherMetricRankingPanel(
      stations: value.weatherStations,
      snapshot: value.weather,
      valueOf: (o) => o.windSpeed,
      windDirectionOf: (o) => o.windDirection,
      unit: 'm/s',
      fractionDigits: 1,
      requirePositive: true,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
    WeatherRankingTab.gust => WeatherMetricRankingPanel(
      stations: value.weatherStations,
      snapshot: value.weather,
      valueOf: (o) => o.gustSpeed,
      windDirectionOf: (o) => o.gustDirection,
      eventTimeOf: (o) => o.gustTime,
      unit: 'm/s',
      fractionDigits: 1,
      requirePositive: true,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
    WeatherRankingTab.humidity => WeatherMetricRankingPanel(
      stations: value.weatherStations,
      snapshot: value.weather,
      valueOf: (o) => o.humidity?.toDouble(),
      unit: '%',
      fractionDigits: 0,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
    WeatherRankingTab.pressure => WeatherMetricRankingPanel(
      stations: value.weatherStations,
      snapshot: value.weather,
      valueOf: (o) => o.pressure,
      unit: 'hPa',
      fractionDigits: 1,
      mapLayerId: tab.mapLayerId,
      onRefresh: _reload,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = _selectedSecond;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.weatherRankingTitle),
        actions: [
          if (_pickerTimes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Tooltip(
                message: l10n.weatherRankingPickTime,
                child: TextButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule, size: 18),
                  // A past snapshot is not the current weather, so the label
                  // stops saying 「最新」 the moment the user leaves it.
                  label: Text(
                    selected == null
                        ? l10n.weatherRankingLatest
                        : rankingTimeLabel(selected),
                  ),
                ),
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            for (final tab in WeatherRankingTab.values)
              Tab(text: tab.label(l10n)),
          ],
        ),
      ),
      body: FutureBuilder<Result<_RankingData>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            final previous = _loaded;
            if (previous != null) return _tabsFor(previous);
            return const LoadingView();
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return ErrorView(
              headline: l10n.commonFetchFailed,
              onRetry: _reload,
            );
          }
          return switch (snapshot.data!) {
            Err() => ErrorView(
              headline: l10n.commonFetchFailed,
              onRetry: _reload,
            ),
            Ok(:final value) => () {
              _loaded = value;
              return _tabsFor(value);
            }(),
          };
        },
      ),
    );
  }
}
