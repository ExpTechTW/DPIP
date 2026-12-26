/// The rainfall tab of the weather ranking page.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/domain/observation/weather_station.dart';
import 'package:dpip/features/weather/domain/rain/rain_interval.dart';
import 'package:dpip/features/weather/domain/rain/rain_snapshot.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_cache.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_panel_parts.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking_row.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Localised labels for [RainInterval] (domain stays Flutter-free).
extension on RainInterval {
  String label(AppLocalizations l10n) => switch (this) {
    RainInterval.now => l10n.rainIntervalNow,
    RainInterval.min10 => l10n.rainInterval10m,
    RainInterval.hour1 => l10n.rainInterval1h,
    RainInterval.hour3 => l10n.rainInterval3h,
    RainInterval.hour6 => l10n.rainInterval6h,
    RainInterval.hour12 => l10n.rainInterval12h,
    RainInterval.hour24 => l10n.rainInterval24h,
    RainInterval.day2 => l10n.rainInterval2d,
    RainInterval.day3 => l10n.rainInterval3d,
  };
}

/// Chip strip + ranked list for rainfall.
class RainRankingPanel extends StatefulWidget {
  const RainRankingPanel({
    super.key,
    required this.stations,
    required this.snapshot,
    required this.mapLayerId,
    required this.onRefresh,
  });

  final Map<String, WeatherStation> stations;

  /// `null` when the picked time has no rain snapshot at or before it.
  final RainSnapshot? snapshot;
  final String mapLayerId;
  final Future<void> Function() onRefresh;

  @override
  State<RainRankingPanel> createState() => _RainRankingPanelState();
}

class _RainRankingPanelState extends State<RainRankingPanel> {
  RainInterval _interval = RainInterval.now;

  final RankingCache _cache = RankingCache();

  List<RankedObservation> _ranked(RainSnapshot snapshot) => _cache.resolve(
    stations: widget.stations,
    snapshot: snapshot,
    choice: _interval,
    rank: () => rankRain(
      stations: widget.stations,
      snapshot: snapshot,
      interval: _interval,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final snapshot = widget.snapshot;
    if (snapshot == null) {
      // No snapshot at or before the picked time. Saying so beats drawing a
      // later one under the time in the app bar.
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: emptyRankingList(
          icon: Icons.umbrella_outlined,
          message: l10n.weatherRankingRainMissingAt,
        ),
      );
    }
    final ranked = _ranked(snapshot);

    return rankingPanel(
      context,
      onRefresh: widget.onRefresh,
      chips: [
        for (final option in RainInterval.values)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: ChoiceChip(
              label: Text(option.label(l10n)),
              selected: _interval == option,
              onSelected: (_) => setState(() => _interval = option),
            ),
          ),
      ],
      snapshotTime: snapshot.time,
      count: ranked.length,
      list: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          0,
          AppSpacing.xs,
          0,
          rankingBottomPad(context),
        ),
        // Off-screen gauges are not built. The ranked order and the
        // labels of the rows that are on screen stay the same.
        itemCount: ranked.isEmpty ? 1 : ranked.length,
        itemBuilder: (context, index) {
          if (ranked.isEmpty) {
            return emptyRankingBox(
              icon: Icons.umbrella_outlined,
              message: l10n.weatherRankingEmpty,
            );
          }
          final item = ranked[index];
          final label = item.value == item.value.roundToDouble()
              ? '${item.value.toStringAsFixed(0)} mm'
              : '${item.value.toStringAsFixed(1)} mm';
          return WeatherRankingRow(
            rank: index + 1,
            item: item,
            merge: RankingMerge.none,
            valueLabel: label,
            fraction: ranked.first.value == 0
                ? 0
                : item.value / ranked.first.value,
            onTap: () => openRankedStationOnMap(
              context,
              layerId: widget.mapLayerId,
              item: item,
            ),
          );
        },
      ),
    );
  }
}
