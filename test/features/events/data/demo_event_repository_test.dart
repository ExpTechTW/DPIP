import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/events/data/demo_event_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
}
