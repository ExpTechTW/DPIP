/// Where every FCM data push enters the app, on whichever engine it arrives.
///
/// Wiring, not a feature: a Live Update push needs the earthquake feature's
/// estimate at the device, core's notification path may not import a
/// feature, and awesome_notifications_fcm calls a single top-level function —
/// on its own background engine when the app is not running, where nothing
/// the app wires at launch exists. So this function composes the two, and
/// bootstrap hands it to `NotificationService`.
library;

import 'package:awesome_notifications_fcm/awesome_notifications_fcm.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_push.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/push/ping_push.dart';
import 'package:dpip/features/earthquake/data/live_update/live_update_estimator.dart';
import 'package:flutter/foundation.dart';

/// Drops the server's daily ping, then reads an Android Live Update push
/// (`lu`); every other push takes [onFcmSilentData], exactly as before.
///
/// A push with `lu` carries nothing the ordinary path could draw, so it stops
/// here whatever became of it.
@pragma('vm:entry-point')
Future<void> onPushData(FcmSilentData silentData) => routePushData(silentData);

/// [onPushData], with the two places a push can go open to a test.
@visibleForTesting
Future<void> routePushData(
  FcmSilentData silentData, {
  Future<LiveUpdateOutcome?> Function(Map<String, dynamic> data)? liveUpdate,
  Future<void> Function(FcmSilentData silentData) ordinary = onFcmSilentData,
}) async {
  final data = silentData.data;
  // First, ahead of the Live Update: the ping is for APNs and FCM, and
  // nothing in this app may answer it — see `ping_push.dart`.
  if (isPingPush(data)) {
    Log.debug('push: ping, ignored');
    return;
  }
  if (data != null && data.isNotEmpty) {
    final handled = await (liveUpdate ?? _liveUpdate)(
      data.cast<String, dynamic>(),
    );
    if (handled != null) return;
  }
  await ordinary(silentData);
}

Future<LiveUpdateOutcome?> _liveUpdate(Map<String, dynamic> data) =>
    handleLiveUpdatePush(data, estimator: EewLiveUpdateEstimator.shared());
