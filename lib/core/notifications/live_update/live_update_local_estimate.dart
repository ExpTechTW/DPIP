/// The app's own estimate of an EEW report at the device — the seam between
/// the Live Update, which lives in core, and the estimate itself, which is
/// the earthquake feature's `estimateLocalShaking` over its travel-time table.
///
/// Core may not reach into a feature, so it names only what it needs here;
/// the feature implements [LiveUpdateLocalEstimator], and whoever wires the
/// push entry point hands that implementation in.
library;

import 'package:dpip/core/notifications/live_update/live_update_payload.dart';

/// The intensity the app estimates at the device, on the CWA 0–9 scale, and
/// when the S wave arrives there.
typedef LiveUpdateLocalEstimate = ({int level, DateTime arrival});

/// Estimates a Live Update report at the device.
abstract interface class LiveUpdateLocalEstimator {
  /// The estimate for [push] at the device's position; null when there is no
  /// position to measure from. Never throws.
  Future<LiveUpdateLocalEstimate?> estimate(LiveUpdatePush push);
}
