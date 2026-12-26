import 'package:flutter/foundation.dart' show immutable;

/// What the sky needs from the app it runs in and cannot know by itself: the
/// time, where an error goes, and how strong the device is.
///
/// One `const` instance serves every widget of the app.
@immutable
class SkyHost {
  const SkyHost({
    required this.utcNow,
    required this.reportError,
    required this.isLowEndDevice,
  });

  /// The instant the sky shows, in UTC.
  ///
  /// A device's own clock can be wrong by any amount, so an app that corrects
  /// it passes the corrected one.
  final DateTime Function() utcNow;

  /// Records an error the sky has caught and goes on without: a shader or a
  /// texture that did not load, a readback that failed.
  final void Function(Object error, StackTrace stackTrace, String message)
  reportError;

  /// Whether this device gets the smaller render scale and particle pools.
  /// A probe that throws is reported, and the sky keeps full quality.
  final Future<bool> Function() isLowEndDevice;
}
