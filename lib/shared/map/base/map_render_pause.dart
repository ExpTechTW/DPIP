/// Stops and starts a map's native render loop.
library;

import 'dart:async';

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:maplibre_gl/maplibre_gl.dart';

/// The render-loop switch of one map surface.
///
/// Remembers what the platform was last told, so `setRenderPaused` goes out on
/// a transition only, and tells a resume that failed because the view is
/// detached from one whose renderer is stuck. *When* to pause is the surface's
/// decision, not this one's.
class MapRenderPause {
  MapRenderPause({
    required void Function(String Function() message) trace,
    required this.onResumeFailed,
    // ignore: prefer_initializing_formals
  }) : _trace = trace;

  final void Function(String Function() message) _trace;

  /// Called when a resume ended without a frame although its view could draw.
  final void Function(MapLibreMapController controller) onResumeFailed;

  /// Last-applied pause state.
  bool get applied => _applied;
  bool _applied = false;

  /// Forgets the last state: the native view it was sent to is gone, and a new
  /// one starts out running.
  void reset() => _applied = false;

  /// Sends [pause] to [controller] unless that is what it was last told.
  void apply(MapLibreMapController controller, {required bool pause}) {
    if (pause == _applied) return;
    _applied = pause;
    final started = Stopwatch()..start();
    unawaited(
      controller
          .setRenderPaused(pause)
          .then(
            (_) => _trace(
              () =>
                  'render-sync native-complete pause=$pause '
                  'dt=${started.elapsedMilliseconds}ms',
            ),
          )
          .catchError((Object error, StackTrace stackTrace) {
            _trace(
              () =>
                  'render-sync native-error pause=$pause '
                  'dt=${started.elapsedMilliseconds}ms error=$error',
            );
            if (_isDetachedSurface(error)) return;
            Log.handle(error, stackTrace, 'map render pause');
            if (!pause) onResumeFailed(controller);
          }),
    );
  }

  /// Whether a failed resume merely means the native view is not in the view
  /// hierarchy — in which case it is not a stuck renderer and there is nothing
  /// to recover.
  ///
  /// The fork's watchdog resolves `map#resume` only once MapLibre confirms a
  /// rendered frame, and reports `window: false` when the `MLNMapView` has no
  /// window. Such a view *cannot* draw, so "no frame" describes where the
  /// surface is, not the state of its renderer.
  ///
  /// It happens on the ordinary way out of a nested route. `MainShell` pops a
  /// page when its tab is left, but go_router freezes an inactive branch's exit
  /// transition, so the page is still mounted — detached — when the user
  /// returns and the shell resumes every surface the branch owns. Treating that
  /// as a fault used to throw the platform view away and rebuild it (a style
  /// reload and every layer remounted) for a map already on its way off screen,
  /// and log an exception the user could do nothing about.
  bool _isDetachedSurface(Object error) {
    if (error is! PlatformException || error.code != 'map_resume_timeout') {
      return false;
    }
    final details = error.details;
    final detached = details is Map && details['window'] == false;
    if (detached) {
      _trace(() => 'render-sync resume ignored: surface is not in a window');
    }
    return detached;
  }
}
