import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/events/data/demo_event_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'demo repository serves several active events and their detail',
    () async {
      const repository = DemoEventRepository();
      final cards = (await repository.activeEvents()).valueOrNull!;
      expect(cards.length, greaterThan(2));
      expect(cards.every((card) => card.isActiveAt(AppTime.utc)), isTrue);
      final detail = await repository.detail(id: cards.first.id);
      expect(detail.isOk, isTrue);
    },
  );

  test('every demo detail covers townships the map can frame', () async {
    const repository = DemoEventRepository();
    final boundaries = await TownBoundaries.load();
    for (final card in (await repository.activeEvents()).valueOrNull!) {
      final detail = (await repository.detail(id: card.id)).valueOrNull!;
      final area = detail.latest.area;
      expect(area, isNotEmpty, reason: card.title);
      for (final code in area) {
        expect(boundaries.boundsFor('$code'), isNotNull, reason: '$code');
      }
    }
  });
}
