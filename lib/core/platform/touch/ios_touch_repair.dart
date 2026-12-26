/// Ends the touches iOS starts and never finishes.
///
/// Sometimes a touch's release never reaches Flutter: no up, no cancel.
/// Flutter then holds the pointer down forever. Every recognizer that took it
/// stays mid-gesture, so a drag never ends: the Home sheet follows the next
/// touches but never snaps, and is left wherever they let go.
///
/// Two places lose it:
///
///  * **A real device.** On iOS 26, a Home-sheet drag released at the top edge
///    (status bar, Dynamic Island) sometimes ends with no up or cancel. The
///    Home map is a full-screen platform view, so the sheet's touches reach
///    Flutter through its `ForwardingGestureRecognizer`, and that release
///    never arrives. The engine does not recover either: when the next touch
///    reuses the lost `UITouch`'s address — so the same `device` — its
///    pointer converter synthesizes a hover and a fresh down, and never
///    cancels the old pointer.
///  * **The Simulator.** Releasing the mouse outside the device's screen, past
///    its top edge or over the Dynamic Island, sends no end at all.
///
/// [TouchRepair] cancels the lost pointer when its device is heard from again,
/// before anything else from it reaches the framework. On the Simulator two
/// more rules apply, both wrong on a real device: any new touch ends every
/// older one, since the mouse is one touch; and a touch left silent at the top
/// edge for [IosTouchRepair.silence] is cancelled there and then.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

abstract final class IosTouchRepair {
  const IosTouchRepair._();

  /// How long a touch at the top edge may go unheard on the Simulator before
  /// it is taken as released. A mouse held still there sends nothing either,
  /// and is cut short after this — a price only the Simulator pays. A real
  /// finger held at the top edge can go 350 ms with no event and then carry
  /// on, so this rule never runs on a device.
  static const silence = Duration(milliseconds: 250);

  /// Puts [TouchRepair] in front of the gesture binding's packet handler.
  /// Does nothing off iOS.
  static void install() {
    if (!Platform.isIOS) return;
    // The app's own environment carries no SIMULATOR_* variables, but a
    // Simulator installs every app under its CoreSimulator device folder; a
    // device installs them under /private/var/containers.
    final simulator =
        kDebugMode && Platform.resolvedExecutable.contains('/CoreSimulator/');
    final dispatcher = GestureBinding.instance.platformDispatcher;
    final handle = dispatcher.onPointerDataPacket;
    if (handle == null) return;
    final repair = TouchRepair(simulator: simulator);
    if (!simulator) {
      dispatcher.onPointerDataPacket = (packet) {
        handle(ui.PointerDataPacket(data: repair.process(packet.data)));
      };
      return;
    }
    dispatcher.onPointerDataPacket = (packet) {
      handle(ui.PointerDataPacket(data: repair.process(packet.data)));
      final topEdge = dispatcher.implicitView?.padding.top ?? 0;
      for (final datum in packet.data) {
        if (datum.kind != ui.PointerDeviceKind.touch) continue;
        if (datum.change != ui.PointerChange.down &&
            datum.change != ui.PointerChange.move) {
          continue;
        }
        if (datum.physicalY > topEdge) continue;
        Timer(silence, () {
          final cancel = repair.cancelIfSilent(datum, silence);
          if (cancel == null) return;
          handle(ui.PointerDataPacket(data: [cancel]));
        });
      }
    };
  }
}

/// Cancels a touch that lost its end, once it is clearly lost.
///
/// Always: when a touch's device is heard from again — an add, a hover or a
/// down — while that device's previous pointer is still down. Two fingers on
/// the screen at once are two `UITouch` objects, so two devices; the same
/// device starting over can only mean the touch before it was never ended.
///
/// With [simulator]: also when any new touch starts in a later packet. The
/// mouse is one touch, so a second can only mean the first lost its end. The
/// Simulator's Option-key pinch puts both fingers down in the same packet, and
/// touches that start together are left alone.
///
/// The cancel goes in ahead of the event that gave the loss away, at the lost
/// touch's last position, so the framework sees an ordinary cancelled gesture
/// before the next one begins.
class TouchRepair {
  TouchRepair({this.simulator = false});

  /// Whether the Simulator's extra rule applies — see the class doc.
  final bool simulator;

  final Map<int, ui.PointerData> _down = {};

  List<ui.PointerData> process(List<ui.PointerData> data) {
    final startedHere = <int>{};
    final out = <ui.PointerData>[];
    for (final datum in data) {
      if (datum.kind != ui.PointerDeviceKind.touch) {
        out.add(datum);
        continue;
      }
      switch (datum.change) {
        case ui.PointerChange.add:
        case ui.PointerChange.hover:
        case ui.PointerChange.down:
          final stale = _down[datum.device];
          if (stale != null && !startedHere.contains(datum.device)) {
            _down.remove(datum.device);
            _emitCancel(out, stale, datum);
          }
          if (datum.change != ui.PointerChange.down) break;
          if (simulator) {
            for (final lost in [..._down.keys]) {
              if (startedHere.contains(lost)) continue;
              _emitCancel(out, _down.remove(lost)!, datum);
            }
          }
          startedHere.add(datum.device);
          _down[datum.device] = datum;
        case ui.PointerChange.move:
          if (_down.containsKey(datum.device)) _down[datum.device] = datum;
        case ui.PointerChange.up:
        case ui.PointerChange.cancel:
        case ui.PointerChange.remove:
          _down.remove(datum.device);
        default:
          break;
      }
      out.add(datum);
    }
    return out;
  }

  void _emitCancel(
    List<ui.PointerData> out,
    ui.PointerData lost,
    ui.PointerData next,
  ) {
    final cancel = _cancel(lost, next.timeStamp);
    Log.debug(
      'ios touch repair: cancelled lost touch #${cancel.pointerIdentifier} '
      'before ${next.change.name} #${next.pointerIdentifier}',
    );
    out.add(cancel);
  }

  /// The cancel for [last]'s touch if [last] is still the latest thing heard
  /// from it, [after] later; null once it has moved on or ended.
  ui.PointerData? cancelIfSilent(ui.PointerData last, Duration after) {
    if (!identical(_down[last.device], last)) return null;
    _down.remove(last.device);
    return _cancel(last, last.timeStamp + after);
  }

  static ui.PointerData _cancel(ui.PointerData last, Duration timeStamp) =>
      ui.PointerData(
        viewId: last.viewId,
        timeStamp: timeStamp,
        change: ui.PointerChange.cancel,
        kind: last.kind,
        device: last.device,
        // The engine numbers each touch at its down, and the framework finds
        // the gesture to end by that number: a cancel without it ends nothing.
        pointerIdentifier: last.pointerIdentifier,
        physicalX: last.physicalX,
        physicalY: last.physicalY,
      );
}
