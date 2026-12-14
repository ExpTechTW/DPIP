/// Ends the touches the iOS Simulator starts and never finishes.
///
/// The Simulator turns the mouse into a single touch, and when the button is
/// released outside the device's screen — past its top edge, or over the
/// Dynamic Island — it sends no end for that touch at all: no up, no cancel.
/// Flutter then holds the pointer down forever. Every recognizer that took it
/// stays mid-gesture, so a drag never ends: the Home sheet follows the next
/// touches but never snaps, and is left wherever they let go.
///
/// A touch whose last event was at the top edge — over the status bar and the
/// Dynamic Island, where the release goes missing — and that has been silent
/// for [SimulatorTouchRepair.silence] is cancelled there and then, so the sheet
/// settles the moment the mouse is let go. Any other lost touch is cancelled
/// when the next one starts.
///
/// Debug builds on the Simulator only. A real device always ends a touch, and
/// there two pointers down at once is ordinary multi-touch, not a lost one —
/// the rule below would be wrong on it.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

abstract final class SimulatorTouchRepair {
  const SimulatorTouchRepair._();

  /// How long a touch at the top edge may go unheard before it is taken as
  /// released. A mouse held still there sends nothing either, and is cut short
  /// after this — a price only the Simulator pays.
  static const silence = Duration(milliseconds: 250);

  /// Puts [TouchRepair] in front of the gesture binding's packet handler.
  /// Does nothing outside a debug build on the iOS Simulator.
  static void installIfSimulator() {
    if (!kDebugMode || !Platform.isIOS) return;
    // The app's own environment carries no SIMULATOR_* variables, but a
    // Simulator installs every app under its CoreSimulator device folder; a
    // device installs them under /private/var/containers.
    if (!Platform.resolvedExecutable.contains('/CoreSimulator/')) return;
    final dispatcher = GestureBinding.instance.platformDispatcher;
    final handle = dispatcher.onPointerDataPacket;
    if (handle == null) return;
    final repair = TouchRepair();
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

/// Cancels every touch still down when a new one starts in a later packet.
///
/// The mouse is one touch, so a second can only mean the first lost its end.
/// The Simulator's Option-key pinch puts both fingers down in the same packet,
/// and touches that start together are left alone.
///
/// The cancel goes in ahead of the new touch, at the lost touch's last
/// position, so the framework sees an ordinary cancelled gesture before the
/// next one begins.
class TouchRepair {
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
        case ui.PointerChange.down:
          for (final lost in [..._down.keys]) {
            if (startedHere.contains(lost)) continue;
            out.add(_cancel(_down.remove(lost)!, datum.timeStamp));
          }
          startedHere.add(datum.device);
          _down[datum.device] = datum;
        case ui.PointerChange.move:
          if (_down.containsKey(datum.device)) _down[datum.device] = datum;
        case ui.PointerChange.up:
        case ui.PointerChange.cancel:
          _down.remove(datum.device);
        default:
          break;
      }
      out.add(datum);
    }
    return out;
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
