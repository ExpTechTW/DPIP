/// Keeps a ranking panel from sorting the same stations again.
library;

import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';

/// A panel's last ranking and the inputs it was made from.
///
/// The page rebuilds its panels on every tab swipe and pull-to-refresh frame,
/// and re-sorting several hundred stations for the same answer is what made
/// those stutter.
class RankingCache {
  List<RankedObservation>? _ranked;
  Object? _stations;
  Object? _snapshot;
  Object? _choice;

  /// The kept ranking while its inputs are the same, else a new one from
  /// [rank].
  ///
  /// Identity, not equality, for [stations] and [snapshot]: a refresh hands the
  /// panel new objects, and anything else hands it the same ones. [choice] is
  /// what the reader picked on the panel's chips, compared by equality.
  List<RankedObservation> resolve({
    required Object stations,
    required Object snapshot,
    required Object choice,
    required List<RankedObservation> Function() rank,
  }) {
    final cached = _ranked;
    if (cached != null &&
        identical(_stations, stations) &&
        identical(_snapshot, snapshot) &&
        _choice == choice) {
      return cached;
    }
    final ranked = rank();
    _stations = stations;
    _snapshot = snapshot;
    _choice = choice;
    return _ranked = ranked;
  }
}
