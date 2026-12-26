/// Tells the notify backend whether this Android device can show the
/// earthquake early warning Live Update.
///
/// The backend subscribes the device's existing GCM endpoint to the `la-*`
/// topics the `lu` pushes are published to (notify-server-go
/// `docs/LIVE_ACTIVITY.md` §12, `docs/LIVE_ACTIVITY_PAYLOAD.md` §7 option B)
/// only for a device that has said it can — without this report no Android
/// device ever receives one. `GET /api/v2/notify/{token}/liveupdate/{0|1}`.
///
/// Android 16 and later only: below it the question does not apply and
/// nothing is sent. The value is 1 while promoted notifications are allowed
/// for the app (`NotificationManager.canPostPromotedNotifications()`),
/// notifications are on, and the Live Update's own channel is not blocked; 0
/// otherwise — so a user who turns off any of them stops receiving the pushes
/// too. The channel counts because long-pressing a Live Update and turning
/// it off blocks exactly that, and a push to a blocked channel shows nothing.
///
/// Triggers are the iOS Live Activity report's: launch, return to the
/// foreground, and every device-location report the backend accepts — the
/// services host passes them to [LiveUpdateRegistration.ensure]. The
/// capability is read afresh on each, which is how a change in the system
/// settings is noticed: the user has to come back to the app to make one.
/// An unchanged pair inside `maxAge` costs nothing — no request is made.
library;

import 'dart:async';

import 'package:dpip/core/notifications/push/notify_report_registration.dart';
import 'package:dpip/core/settings/setting_keys.dart';

/// Sends one report; throws a `DioException` on a non-2xx answer.
typedef LiveUpdateReport = Future<void> Function(String token, bool enabled);

/// Keeps the backend's copy of the (push token, capability) pair current, with
/// the machinery every per-device report shares
/// ([NotifyReportRegistration]): pending until a 2xx answers for the same pair
/// or a 400 refuses it, again after six hours, nothing before the device is
/// registered (a 401 is not remembered), behind the location report in the
/// notify lane, and one pass at a time. A failure worth retrying (no answer,
/// 5xx, 408, 429) is retried once, five minutes later; after that it waits
/// for the next trigger.
class LiveUpdateRegistration extends NotifyReportRegistration {
  LiveUpdateRegistration({
    required super.settings,
    required super.token,
    required super.registered,
    required this._capable,
    required this._report,
    super.now,
    super.maxAge,
    super.failedRetry,
  }) : super(
         reportedHash: SettingKeys.liveUpdateReportedHash,
         reportedAtMs: SettingKeys.liveUpdateReportedAtMs,
         name: 'live update',
         retryOnce: true,
       );

  /// The device's capability now; null when the question does not apply.
  final Future<bool?> Function() _capable;
  final LiveUpdateReport _report;

  bool _started = false;

  /// Starts reporting, with a first pass for the launch. The services host
  /// calls it once onboarding is complete; the launch's location work holds
  /// the request behind it in the notify lane.
  @override
  void start() {
    if (_started) return;
    _started = true;
    unawaited(ensure('launch'));
  }

  @override
  bool get started => _started;

  @override
  Future<NotifyReport?> current() async {
    final capable = await _capable();
    if (capable == null) return null;
    return (
      identity: '$capable',
      send: (String token) => _report(token, capable),
    );
  }
}
