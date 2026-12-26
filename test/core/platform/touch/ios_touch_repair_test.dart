import 'dart:ui' as ui;

import 'package:dpip/core/platform/touch/ios_touch_repair.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

ui.PointerData _touch(
  ui.PointerChange change,
  int device, {
  int? pointer,
  double y = 100,
  int ms = 0,
}) => ui.PointerData(
  timeStamp: Duration(milliseconds: ms),
  change: change,
  kind: ui.PointerDeviceKind.touch,
  device: device,
  pointerIdentifier: pointer ?? device,
  physicalX: 50,
  physicalY: y,
);

void main() {
  test('on the Simulator, any new touch ends one that never did', () {
    final repair = TouchRepair(simulator: true);
    // The Simulator's lost release: down, a drag, and then nothing.
    repair.process([_touch(ui.PointerChange.down, 1, y: 600)]);
    repair.process([_touch(ui.PointerChange.move, 1, y: 40, ms: 100)]);

    final out = repair.process([
      _touch(ui.PointerChange.down, 2, y: 300, ms: 2000),
    ]);

    expect(out.map((d) => (d.change, d.device)), [
      (ui.PointerChange.cancel, 1),
      (ui.PointerChange.down, 2),
    ]);
    // At the lost touch's last position, at the new touch's time.
    expect(out.first.physicalY, 40);
    expect(out.first.timeStamp, const Duration(milliseconds: 2000));
  });

  // iOS reuses a lost touch's address for the next one, so the two share a
  // device; only the engine's per-touch number tells them apart, and the
  // framework ends a gesture by that number alone.
  test(
    'the cancel ends the lost touch, not the one that reused its device',
    () {
      final repair = TouchRepair();
      final data = [
        ...repair.process([_touch(ui.PointerChange.down, 7, pointer: 11)]),
        ...repair.process([
          _touch(ui.PointerChange.move, 7, pointer: 11, ms: 50),
        ]),
        ...repair.process([
          _touch(ui.PointerChange.down, 7, pointer: 12, ms: 900),
        ]),
        ...repair.process([
          _touch(ui.PointerChange.up, 7, pointer: 12, ms: 950),
        ]),
      ];
      final events = PointerEventConverter.expand(data, (_) => 1).toList();

      expect(events.whereType<PointerCancelEvent>().single.pointer, 11);
      expect(events.whereType<PointerDownEvent>().map((e) => e.pointer), [
        11,
        12,
      ]);
      expect(events.whereType<PointerUpEvent>().single.pointer, 12);
      expect(
        events.map((e) => e.runtimeType),
        containsAllInOrder([PointerCancelEvent, PointerDownEvent]),
      );
    },
  );

  test('a touch silent at the top edge is cancelled where it stopped', () {
    final repair = TouchRepair();
    repair.process([_touch(ui.PointerChange.down, 1, pointer: 5, y: 600)]);
    final last = _touch(ui.PointerChange.move, 1, pointer: 5, y: 20, ms: 80);
    repair.process([last]);

    final cancel = repair.cancelIfSilent(
      last,
      const Duration(milliseconds: 250),
    )!;
    expect(cancel.change, ui.PointerChange.cancel);
    expect(cancel.pointerIdentifier, 5);
    expect(cancel.physicalY, 20);
    expect(cancel.timeStamp, const Duration(milliseconds: 330));

    // Ended now: the next touch is not preceded by a second cancel.
    final next = [_touch(ui.PointerChange.down, 1, pointer: 6, ms: 900)];
    expect(repair.process(next), next);
  });

  test('a touch that moved on or ended since is not cancelled', () {
    final repair = TouchRepair();
    final first = _touch(ui.PointerChange.down, 1, y: 20);
    repair.process([first]);
    repair.process([_touch(ui.PointerChange.move, 1, y: 300, ms: 50)]);
    expect(repair.cancelIfSilent(first, Duration.zero), isNull);

    final last = _touch(ui.PointerChange.move, 1, y: 10, ms: 60);
    repair.process([last]);
    repair.process([_touch(ui.PointerChange.up, 1, y: 10, ms: 70)]);
    expect(repair.cancelIfSilent(last, Duration.zero), isNull);
  });

  test('touches that end normally are passed through untouched', () {
    final repair = TouchRepair();
    final sent = [
      [_touch(ui.PointerChange.down, 1)],
      [_touch(ui.PointerChange.up, 1, ms: 100)],
      [_touch(ui.PointerChange.down, 2, ms: 200)],
      [_touch(ui.PointerChange.cancel, 2, ms: 300)],
      [_touch(ui.PointerChange.down, 3, ms: 400)],
    ];
    for (final packet in sent) {
      expect(repair.process(packet), packet);
    }
  });

  // The device trace: pointer 7 dragged to the top edge and was never ended;
  // the next touch reused its UITouch address, and the engine's converter
  // sent a synthesized hover and then the new down on that same device.
  test('a device heard from again ends its lost touch before the hover', () {
    final repair = TouchRepair();
    repair.process([_touch(ui.PointerChange.down, 9, pointer: 7, y: 600)]);
    repair.process([_touch(ui.PointerChange.move, 9, pointer: 7, y: 40)]);

    final out = repair.process([
      _touch(ui.PointerChange.hover, 9, pointer: 0, y: 447, ms: 800),
      _touch(ui.PointerChange.down, 9, pointer: 8, y: 447, ms: 800),
    ]);

    expect(out.map((d) => (d.change, d.pointerIdentifier)), [
      (ui.PointerChange.cancel, 7),
      (ui.PointerChange.hover, 0),
      (ui.PointerChange.down, 8),
    ]);
    expect(out.first.physicalY, 40);
  });

  test('on a device, a second finger leaves the first one down', () {
    final repair = TouchRepair();
    repair.process([_touch(ui.PointerChange.down, 1)]);
    // A later packet, a different UITouch: ordinary multi-touch.
    final second = [_touch(ui.PointerChange.down, 2, ms: 300)];
    expect(repair.process(second), second);
    final ups = [
      _touch(ui.PointerChange.up, 1, ms: 400),
      _touch(ui.PointerChange.up, 2, ms: 400),
    ];
    expect(repair.process(ups), ups);
  });

  test('on a device, the same device starting over ends its lost touch', () {
    final repair = TouchRepair();
    repair.process([_touch(ui.PointerChange.down, 5, pointer: 1)]);
    final out = repair.process([
      _touch(ui.PointerChange.down, 5, pointer: 2, ms: 900),
    ]);
    expect(out.map((d) => (d.change, d.pointerIdentifier)), [
      (ui.PointerChange.cancel, 1),
      (ui.PointerChange.down, 2),
    ]);
  });

  test('two touches that start in the same packet are a pinch, not a loss', () {
    final repair = TouchRepair(simulator: true);
    final pinch = [
      _touch(ui.PointerChange.down, 1),
      _touch(ui.PointerChange.down, 2),
    ];
    expect(repair.process(pinch), pinch);
    final moves = [
      _touch(ui.PointerChange.move, 1, ms: 16),
      _touch(ui.PointerChange.move, 2, ms: 16),
    ];
    expect(repair.process(moves), moves);
  });
}
