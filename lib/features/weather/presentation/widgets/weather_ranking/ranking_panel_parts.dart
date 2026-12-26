/// What the ranking panels share: their frame, their clock labels, their sort
/// and merge chips, the line, the rows and the empty state of a list, and the
/// way from a row to the map.
///
/// The widgets here are functions, not classes, so that a panel's tree is the
/// one it would write out by hand.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking_row.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/camera/map_station_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

final DateFormat _snapshotFormat = DateFormat('yyyy/MM/dd HH:mm');

/// Taipei date and time of a snapshot, as the line over a ranking shows it.
String formatRankingSnapshotTime(int unixSeconds) {
  final taipei = AppTime.taipei(
    DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true),
  );
  return _snapshotFormat.format(taipei);
}

/// Taipei wall-clock `HH:mm` for an occurrence timestamp.
String formatRankingClock(int unixSeconds) {
  final taipei = AppTime.taipei(
    DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true),
  );
  return clockFormat.format(taipei);
}

/// Ranking list → map tab: focus camera + open station sheet.
void openRankedStationOnMap(
  BuildContext context, {
  required String layerId,
  required RankedObservation item,
}) {
  context.read<MapStationHandoff>().request(
    layerId: layerId,
    stationId: item.id,
    latitude: item.station.latitude,
    longitude: item.station.longitude,
  );
  context.goNamed(AppRoutes.map);
}

/// Bottom inset so the last ranked rows aren't hidden by the shell's
/// bottom nav bar (extendBody scaffolds). Same value every nested /data page
/// uses. With `extendBody: true` the bar floats over the page body, so its
/// own height plus the safe-area inset has to be padded away by the list.
double rankingBottomPad(BuildContext context) =>
    AppSpacing.xl + MediaQuery.paddingOf(context).bottom;

/// How full the bar of the row at [index] is drawn: its place between the
/// lowest and the highest value of [ranked].
double rankingFillFraction({
  required List<RankedObservation> ranked,
  required int index,
  required bool ascending,
}) {
  if (ranked.isEmpty) return 0;
  if (ranked.length == 1) return 1;
  final minV = ascending ? ranked.first.value : ranked.last.value;
  final maxV = ascending ? ranked.last.value : ranked.first.value;
  final range = maxV - minV;
  if (range == 0) return 1;
  return (ranked[index].value - minV) / range;
}

/// The merge after a tap on the [tapped] chip: a second tap on the active one
/// takes the merge off again.
RankingMerge toggleRankingMerge(RankingMerge current, RankingMerge tapped) =>
    current == tapped ? RankingMerge.none : tapped;

/// A caption between the chips of a panel's strip.
Widget rankingChipLabel(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(right: AppSpacing.sm),
  child: Center(
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  ),
);

/// The end of a panel's chip strip: which way the list is sorted, and what its
/// stations are merged to.
List<Widget> rankingSortAndMergeChips(
  BuildContext context, {
  required bool ascending,
  required ValueChanged<bool> onAscending,
  required RankingMerge merge,
  required ValueChanged<RankingMerge> onMerge,
}) {
  final l10n = AppLocalizations.of(context);
  return [
    Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(l10n.reportFilterOrderDesc),
        selected: !ascending,
        onSelected: (_) => onAscending(false),
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(l10n.reportFilterOrderAsc),
        selected: ascending,
        onSelected: (_) => onAscending(true),
      ),
    ),
    const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: VerticalDivider(indent: AppSpacing.md, endIndent: AppSpacing.md),
    ),
    rankingChipLabel(context, l10n.weatherRankingMergeTo),
    Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(l10n.weatherRankingMergeTown),
        selected: merge == RankingMerge.town,
        onSelected: (_) => onMerge(RankingMerge.town),
      ),
    ),
    ChoiceChip(
      label: Text(l10n.weatherRankingMergeCounty),
      selected: merge == RankingMerge.county,
      onSelected: (_) => onMerge(RankingMerge.county),
    ),
  ];
}

/// The line over a ranking: the snapshot it was made from, and how many rows
/// it has.
Widget rankingMeta(
  BuildContext context, {
  required int snapshotTime,
  required int count,
}) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  child: Text(
    AppLocalizations.of(context)
        .weatherRankingMeta(formatRankingSnapshotTime(snapshotTime), count),
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  ),
);

/// What stands in the list's place while it has no row to show.
Widget emptyRankingBox({required IconData icon, required String message}) =>
    SizedBox(
      height: 240,
      child: EmptyView(icon: icon, message: message),
    );

/// [emptyRankingBox] as a list, so that a pull still refreshes it.
Widget emptyRankingList({required IconData icon, required String message}) =>
    ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [emptyRankingBox(icon: icon, message: message)],
    );

/// A panel: the strip of [chips], the line over the ranking, and the [list],
/// which a pull refreshes.
Widget rankingPanel(
  BuildContext context, {
  required Future<void> Function() onRefresh,
  required List<Widget> chips,
  required int snapshotTime,
  required int count,
  required Widget list,
}) => RefreshIndicator(
  onRefresh: onRefresh,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: kToolbarHeight,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          children: chips,
        ),
      ),
      rankingMeta(context, snapshotTime: snapshotTime, count: count),
      Expanded(child: list),
    ],
  ),
);

/// The rows of a ranking that is sorted [ascending] or not and merged by
/// [merge], or its empty state with [emptyIcon].
///
/// [valueLabel] is a row's value with its unit; [leadingExtra] is what stands
/// before it, where a metric has such a thing.
Widget sortedRankingList(
  BuildContext context, {
  required List<RankedObservation> ranked,
  required bool ascending,
  required RankingMerge merge,
  required IconData emptyIcon,
  required String mapLayerId,
  required String Function(double value) valueLabel,
  Widget? Function(BuildContext context, RankedObservation item)? leadingExtra,
}) {
  if (ranked.isEmpty) {
    return emptyRankingList(
      icon: emptyIcon,
      message: AppLocalizations.of(context).weatherRankingEmpty,
    );
  }
  return ListView.builder(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs)
        .copyWith(bottom: rankingBottomPad(context)),
    itemCount: ranked.length,
    itemBuilder: (context, index) {
      final item = ranked[index];
      return WeatherRankingRow(
        rank: index + 1,
        item: item,
        merge: merge,
        valueLabel: valueLabel(item.value),
        fraction: rankingFillFraction(
          ranked: ranked,
          index: index,
          ascending: ascending,
        ),
        leadingExtra: leadingExtra?.call(context, item),
        // Only an extreme or a gust has a time of its own; any other reading
        // is the snapshot's, whose clock is on the line above the list.
        eventTimeLabel: item.eventTime == null
            ? null
            : formatRankingClock(item.eventTime!),
        onTap: () =>
            openRankedStationOnMap(context, layerId: mapLayerId, item: item),
      );
    },
  );
}
