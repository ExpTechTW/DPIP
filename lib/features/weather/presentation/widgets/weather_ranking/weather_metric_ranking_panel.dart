/// The tab of the weather ranking page for one plain weather metric: wind,
/// gust, humidity or pressure.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_cache.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_panel_parts.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Chip strip (sort + merge) + ranked list for a weather metric.
class WeatherMetricRankingPanel extends StatefulWidget {
  const WeatherMetricRankingPanel({
    super.key,
    required this.stations,
    required this.snapshot,
    required this.valueOf,
    required this.unit,
    required this.fractionDigits,
    required this.mapLayerId,
    required this.onRefresh,
    this.windDirectionOf,
    this.eventTimeOf,
    this.requirePositive = false,
  });

  final Map<String, WeatherStation> stations;
  final WeatherSnapshot snapshot;
  final double? Function(WeatherObservation o) valueOf;
  final int? Function(WeatherObservation o)? windDirectionOf;
  final int? Function(WeatherObservation o)? eventTimeOf;
  final String unit;
  final int fractionDigits;
  final String mapLayerId;
  final Future<void> Function() onRefresh;
  final bool requirePositive;

  @override
  State<WeatherMetricRankingPanel> createState() =>
      _WeatherMetricRankingPanelState();
}

class _WeatherMetricRankingPanelState extends State<WeatherMetricRankingPanel> {
  bool _ascending = false;
  RankingMerge _merge = RankingMerge.none;

  final RankingCache _cache = RankingCache();

  /// The accessor closures are deliberately no part of the cache's inputs — the
  /// parent creates them anew per build, and each panel sits in a fixed
  /// [TabBarView] slot, so the same State never sees a different metric.
  List<RankedObservation> _ranked() => _cache.resolve(
    stations: widget.stations,
    snapshot: widget.snapshot,
    choice: (_ascending, _merge),
    rank: () => rankWeather(
      stations: widget.stations,
      snapshot: widget.snapshot,
      valueOf: widget.valueOf,
      windDirectionOf: widget.windDirectionOf,
      eventTimeOf: widget.eventTimeOf,
      ascending: _ascending,
      merge: _merge,
      requirePositive: widget.requirePositive,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ranked = _ranked();

    return rankingPanel(
      context,
      onRefresh: widget.onRefresh,
      chips: [
        rankingChipLabel(context, l10n.weatherRankingBy),
        ...rankingSortAndMergeChips(
          context,
          ascending: _ascending,
          onAscending: (value) => setState(() => _ascending = value),
          merge: _merge,
          onMerge: (tapped) =>
              setState(() => _merge = toggleRankingMerge(_merge, tapped)),
        ),
      ],
      snapshotTime: widget.snapshot.time,
      count: ranked.length,
      list: sortedRankingList(
        context,
        ranked: ranked,
        ascending: _ascending,
        merge: _merge,
        emptyIcon: Icons.inbox_outlined,
        mapLayerId: widget.mapLayerId,
        valueLabel: (value) =>
            '${value.toStringAsFixed(widget.fractionDigits)} ${widget.unit}',
        leadingExtra: _windArrow,
      ),
    );
  }

  /// The way the wind blows, on a row of a station that measures it.
  static Widget? _windArrow(BuildContext context, RankedObservation item) {
    final dir = item.windDirection;
    if (dir == null) return null;
    // Meteorological "from" → blow-to for Icons.navigation.
    final radians = degToRad(dir + 180);
    return Transform.rotate(
      angle: radians,
      child: Icon(
        Icons.navigation,
        size: AppSpacing.lg,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
