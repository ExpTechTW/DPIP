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
import 'package:dpip/core/notifications/live_update/live_update_push.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/features/earthquake/data/live_update_estimator.dart';

/// Reads an Android Live Update push (`lu`) first; every other push takes
/// [onFcmSilentData], exactly as before.
///
/// A push with `lu` carries nothing the ordinary path could draw, so it stops
/// here whatever became of it.
@pragma('vm:entry-point')
Future<void> onPushData(FcmSilentData silentData) async {
  final data = silentData.data;
  if (data != null && data.isNotEmpty) {
    final handled = await handleLiveUpdatePush(
      data.cast<String, dynamic>(),
      estimator: EewLiveUpdateEstimator.shared(),
    );
    if (handled != null) return;
  }
  await onFcmSilentData(silentData);
}
