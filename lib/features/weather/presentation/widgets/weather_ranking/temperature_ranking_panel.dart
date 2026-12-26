/// The temperature tab of the weather ranking page.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_cache.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_panel_parts.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Localised labels for [TempRankMetric] (domain stays Flutter-free).
extension on TempRankMetric {
  String label(AppLocalizations l10n) => switch (this) {
    TempRankMetric.current => l10n.weatherRankingCurrent,
    TempRankMetric.high => l10n.weatherRankingExtremeHigh,
    TempRankMetric.low => l10n.weatherRankingExtremeLow,
    TempRankMetric.range => l10n.weatherRankingExtremeRange,
  };

  /// Coldest-first for the daily low, hottest/widest otherwise.
  bool get ascendingByDefault => this == TempRankMetric.low;
}

/// Temperature: the reading in the snapshot, or one of the day's recorded
/// extremes (high / low / diurnal range) with its occurrence time.
///
/// The extremes used to be a tab of their own, which read as "only temperature
/// has extremes". They are one field with the reading, so they share one tab
/// and one chip strip.
class TemperatureRankingPanel extends StatefulWidget {
  const TemperatureRankingPanel({
    super.key,
    required this.stations,
    required this.snapshot,
    required this.initialMetric,
    required this.mapLayerId,
    required this.onRefresh,
  });

  final Map<String, WeatherStation> stations;
  final WeatherSnapshot snapshot;
  final TempRankMetric initialMetric;
  final String mapLayerId;
  final Future<void> Function() onRefresh;

  @override
  State<TemperatureRankingPanel> createState() =>
      _TemperatureRankingPanelState();
}

class _TemperatureRankingPanelState extends State<TemperatureRankingPanel> {
  late TempRankMetric _metric = widget.initialMetric;
  late bool _ascending = widget.initialMetric.ascendingByDefault;
  RankingMerge _merge = RankingMerge.none;

  final RankingCache _cache = RankingCache();

  List<RankedObservation> _ranked() => _cache.resolve(
    stations: widget.stations,
    snapshot: widget.snapshot,
    choice: (_metric, _ascending, _merge),
    rank: () => rankTemperature(
      stations: widget.stations,
      snapshot: widget.snapshot,
      metric: _metric,
      ascending: _ascending,
      merge: _merge,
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
        for (final metric in TempRankMetric.values)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: ChoiceChip(
              label: Text(metric.label(l10n)),
              selected: _metric == metric,
              onSelected: (_) => setState(() {
                _metric = metric;
                // Daily low reads coldest-first; everything else reads
                // hottest / widest first.
                _ascending = metric.ascendingByDefault;
              }),
            ),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: VerticalDivider(
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
          ),
        ),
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
        emptyIcon: Icons.thermostat_auto_outlined,
        mapLayerId: widget.mapLayerId,
        valueLabel: (value) => '${value.toStringAsFixed(1)} °C',
      ),
    );
  }
}
