/// Lets touches over a display-only map reach Flutter without passing through
/// the map's native view (iOS).
///
/// On Flutter 3.50.3 a platform view claims every touch inside its frame and
/// forwards it to Flutter through a gesture recognizer, and on iOS 26 that
/// route loses releases. The Home map fills the screen under the weather
/// sheet, so lost releases left the sheet stuck mid-way. `TouchPassthroughPlugin`
/// on the native side takes every map with all gestures off out of UIKit's
/// hit-testing, so touches land on the Flutter view directly.
///
/// Call it once the map's native view exists — its style load is the reliable
/// moment, and it fires again after a native view is recreated. Interactive
/// maps are never touched.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class TouchPassthrough {
  const TouchPassthrough._();

  static const MethodChannel _channel = MethodChannel(
    'com.exptech.dpip/touch_passthrough',
  );

  /// Waits between attempts while no display-only map is found yet.
  ///
  /// On a cold start the style can finish loading before the map's native view
  /// is in a window, and a single call then finds nothing.
  static const List<Duration> _retryDelays = [
    Duration(milliseconds: 250),
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  /// Releases every display-only map's native view from hit-testing, retrying
  /// while none is found. A no-op off iOS. Best-effort: a failure logs and
  /// leaves the map as it was.
  static Future<void> releaseStaticMaps() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      for (var attempt = 0; ; attempt++) {
        final released =
            await _channel.invokeMethod<int>('releaseStaticMaps') ?? 0;
        if (released > 0 || attempt == _retryDelays.length) {
          Log.debug(
            'touch passthrough: released $released display-only map(s) '
            'after ${attempt + 1} attempt(s)',
          );
          return;
        }
        await Future<void>.delayed(_retryDelays[attempt]);
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'touch passthrough');
    }
  }
}
