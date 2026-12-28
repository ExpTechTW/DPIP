/// Turns the track's per-cell dwell into the places card's townships.
///
/// Pure, and given its two lookups rather than a [TownBoundaries] or a
/// [TownDirectory], so the interesting rules — the cap, the night window, the
/// ranking, the county count — can be tested with a fake map of two townships
/// instead of a 350k-vertex boundary table.
///
/// The numbers it works from are the scan's own: milliseconds are not involved,
/// a cell is a 0.01° square, and the seconds have already been capped and
/// attributed to the earlier fix by [TrackStatsAccumulator].
library;

import 'package:dpip/features/year_review/domain/track_stats.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';

/// A township as the aggregation needs it: identity and the two names.
typedef PlaceTown = ({String code, String cityName, String townName});

/// Aggregates per-cell dwell into [PlacesSummary], or null when nothing was
/// recorded.
///
/// [codeAt] resolves a coordinate to a township code (`TownBoundaries.codeAt`);
/// a cell whose centre is at sea resolves to null and is dropped — the time was
/// real but there is no township to claim it. [townOf] resolves the code to
/// names (`TownDirectory.byCode`), and a code this build's directory no longer
/// knows is dropped the same way.
PlacesSummary? aggregatePlaces({
  required Map<int, int> dwellByCell,
  required Map<int, int> nightByCell,
  required String? Function(double lat, double lng) codeAt,
  required PlaceTown? Function(String code) townOf,
}) {
  final dwellByTown = <String, int>{};
  final nightByTown = <String, int>{};
  final towns = <String, PlaceTown>{};

  for (final entry in dwellByCell.entries) {
    final seconds = entry.value;
    if (seconds <= 0) continue;
    final (lat, lng) = TrackStatsAccumulator.cellCentre(entry.key);
    final code = codeAt(lat, lng);
    if (code == null) continue;
    final town = townOf(code);
    if (town == null) continue;
    towns[code] = town;
    dwellByTown[code] = (dwellByTown[code] ?? 0) + seconds;
  }

  if (dwellByTown.isEmpty) return null;

  for (final entry in nightByCell.entries) {
    final seconds = entry.value;
    if (seconds <= 0) continue;
    final (lat, lng) = TrackStatsAccumulator.cellCentre(entry.key);
    final code = codeAt(lat, lng);
    if (code == null || !dwellByTown.containsKey(code)) continue;
    nightByTown[code] = (nightByTown[code] ?? 0) + seconds;
  }

  final ranked = dwellByTown.entries.toList()
    ..sort((a, b) {
      final bySeconds = b.value.compareTo(a.value);
      // A tie is broken by code so two reads of the same history agree, and so
      // the map lights up in a stable order.
      return bySeconds != 0 ? bySeconds : a.key.compareTo(b.key);
    });

  final top = [
    for (final entry in ranked.take(5))
      if (towns[entry.key] case final town?)
        PlaceStay(
          townCode: town.code,
          cityName: town.cityName,
          townName: town.townName,
          hours: entry.value / 3600,
        ),
  ];

  String? overnight;
  var mostNight = 0;
  for (final entry in nightByTown.entries) {
    if (entry.value <= mostNight) continue;
    final town = towns[entry.key];
    if (town == null) continue;
    mostNight = entry.value;
    overnight = '${town.cityName} ${town.townName}';
  }

  final counties = {
    for (final entry in ranked)
      if (towns[entry.key] case final town?) town.cityName,
  };

  return PlacesSummary(
    top: top,
    townCount: dwellByTown.length,
    countyCount: counties.length,
    counties: counties,
    visitedTownCodes: dwellByTown.keys.toSet(),
    overnightTown: mostNight > 0 ? overnight : null,
  );
}
