/// An event stays on its map, but the move to it happens once per show, and a
/// late detail can only fill in the card that is still loading.
library;

import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

MapEventFocus _focus(int id, {bool loading = true}) => MapEventFocus(
  id: id,
  title: 'Heavy rain advisory',
  subtitle: 'Taipei City',
  icon: Icons.warning_amber_outlined,
  loading: loading,
);

void main() {
  test('the focus persists while the framing is one-shot', () {
    final handoff = MapEventHandoff();
    var notices = 0;
    handoff.addListener(() => notices++);
    expect(handoff.takeFraming(), isFalse);

    handoff.show(_focus(1));
    expect(notices, 1);
    expect(handoff.focus!.id, 1);
    expect(handoff.takeFraming(), isTrue);
    expect(handoff.takeFraming(), isFalse);
    expect(handoff.focus!.id, 1);
  });

  test('resolve fills in only the showing it answers', () {
    final handoff = MapEventHandoff();
    final replaced = handoff.show(_focus(2));
    final request = handoff.show(_focus(1));
    handoff.takeFraming();

    // Another card's detail is ignored.
    handoff.resolve(
      _focus(2).withArea(townCodes: const [100]),
      request: replaced,
    );
    expect(handoff.focus!.id, 1);
    expect(handoff.takeFraming(), isFalse);

    handoff.resolve(
      _focus(1).withArea(townCodes: const [100]),
      request: request,
    );
    expect(handoff.focus!.townCodes, [100]);
    expect(handoff.focus!.loading, isFalse);
    expect(handoff.takeFraming(), isTrue);

    // Resolved already: a second answer does not move the map again.
    handoff.resolve(_focus(1).withFailure(), request: request);
    expect(handoff.focus!.failed, isFalse);
  });

  test('of two overlapping retries of one card, only the last counts', () {
    final handoff = MapEventHandoff();
    final first = handoff.show(_focus(1));
    final last = handoff.show(_focus(1));

    handoff.resolve(_focus(1).withFailure(), request: first);
    expect(handoff.focus!.loading, isTrue);

    handoff.resolve(_focus(1).withArea(townCodes: const [100]), request: last);
    expect(handoff.focus!.townCodes, [100]);
  });
}
