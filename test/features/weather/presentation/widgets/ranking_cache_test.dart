import 'package:dpip/features/weather/domain/observation/weather_ranking.dart';
import 'package:dpip/features/weather/presentation/widgets/weather_ranking/ranking_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ranks again only for other inputs', () {
    final cache = RankingCache();
    // Equal but not identical: a refresh hands over new objects.
    final stations = [1], otherStations = [1];
    final snapshot = [2], otherSnapshot = [2];
    var ranked = 0;
    List<RankedObservation> rank() {
      ranked++;
      return [];
    }

    List<RankedObservation> resolve(
      Object stations,
      Object snapshot,
      Object choice,
    ) => cache.resolve(
      stations: stations,
      snapshot: snapshot,
      choice: choice,
      rank: rank,
    );

    final first = resolve(stations, snapshot, (true, RankingMerge.none));
    expect(resolve(stations, snapshot, (true, RankingMerge.none)), same(first));
    expect(ranked, 1);

    resolve(stations, snapshot, (false, RankingMerge.none));
    expect(ranked, 2);
    resolve(stations, snapshot, (false, RankingMerge.town));
    expect(ranked, 3);
    resolve(otherStations, snapshot, (false, RankingMerge.town));
    expect(ranked, 4);
    resolve(otherStations, otherSnapshot, (false, RankingMerge.town));
    expect(ranked, 5);
  });
}
