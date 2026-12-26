/// The notification grants the OS gives this app, and asking for them.
library;

import 'dart:async';
import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/notification_settings_link.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:dpip/core/permissions/system_settings.dart';

/// Reads and requests the ordinary and the critical-alert permission.
class NotificationPermissions {
  const NotificationPermissions({
    required this._settingsLink,
    required this._fetchToken,
  });

  /// Requested alongside the permission it depends on.
  final NotificationSettingsLink _settingsLink;

  /// Fetches the push token again, once a grant makes one available.
  final Future<void> Function() _fetchToken;

  /// Whether the OS has granted notification permission.
  Future<bool> isAllowed() => AwesomeNotifications().isNotificationAllowed();

  /// Whether the critical-alert grant is a thing on this platform at all.
  ///
  /// Lives here rather than as a `Platform.isIOS` at each caller because this is
  /// the platform seam, and because a caller that guessed wrong would be badly
  /// wrong in one direction: [criticalAllowed] answers false on Android — the
  /// permission does not exist there, the notification channel carries the
  /// override instead — so treating that false as "not granted" would put a
  /// permanent, unclearable warning on every Android device.
  bool get criticalApplies => Platform.isIOS;

  /// Whether the **critical-alert** permission is granted — lets EEW override
  /// silent / Do-Not-Disturb (iOS; guarded by the app entitlement). Shown as a
  /// separate onboarding step on iOS.
  Future<bool> criticalAllowed() async {
    try {
      final granted = await AwesomeNotifications().checkPermissionList(
        permissions: const [NotificationPermission.CriticalAlert],
      );
      Log.debug('permission: criticalAllowed -> $granted');
      return granted.contains(NotificationPermission.CriticalAlert);
    } catch (error, stackTrace) {
      // Used to escape and take the caller's whole handler with it, which is
      // one of the ways a permission row can end up doing nothing at all.
      Log.handle(error, stackTrace, 'criticalAllowed');
      return false;
    }
  }

  /// Requests ordinary notification permission. Call from a screen (e.g.
  /// onboarding), not at launch.
  ///
  /// Deliberately does **not** ask for the critical alert — that is
  /// [requestCritical]. iOS treats the two as separate grants, and bundling
  /// them made the critical request unreachable: this method short-circuits on
  /// "already allowed", which is true the moment the ordinary prompt is
  /// answered, so a later tap on the critical-alert row did nothing at all.
  ///
  /// A refusal is reported as [PermissionOutcome.needsSettings] rather than a
  /// bare failure, because both platforms prompt only once: a second tap is
  /// silent, and the caller has to say so instead of appearing to ignore it.
  Future<PermissionOutcome> request() async {
    final already = await AwesomeNotifications().isNotificationAllowed();
    Log.info('permission: notifications, already allowed = $already');
    if (already) {
      unawaited(_settingsLink.provide());
      return PermissionOutcome.granted;
    }

    // Ask the plugin to prompt **only** when iOS has not decided yet.
    //
    // Once the answer is "denied", awesome does not simply return false: it
    // opens the system settings page itself and parks the completion in a
    // queue that only drains when the app comes back. From Dart that is an
    // `await` that may never return — which is exactly what happened here. The
    // notification row logged "tapped", then nothing at all, twice, while the
    // rows that take other paths answered instantly.
    //
    // So a decided-and-denied state skips the plugin entirely and goes
    // straight to the caller's own explain-then-open flow, where the app is
    // the one deciding when to navigate.
    if (!await _canPrompt()) {
      Log.info('permission: notifications already decided — settings only');
      return PermissionOutcome.needsSettings;
    }

    final granted = await AwesomeNotifications()
        .requestPermissionToSendNotifications(
          permissions: const [
            NotificationPermission.Alert,
            NotificationPermission.Sound,
            NotificationPermission.Badge,
          ],
        )
        // A backstop for every other way the plugin can fail to answer.
        // A permission button that hangs is indistinguishable from one
        // that is broken, and the fallback here is a dialog that at least
        // tells the user where to go.
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () {
            Log.warning('permission: notification request never answered');
            return false;
          },
        );
    Log.info('permission: notifications request -> $granted');
    // awesome's permission list cannot ask for the iOS Settings row, so it is
    // requested as soon as there is a grant for it to ride on.
    if (granted) unawaited(_settingsLink.provide());

    if (granted) {
      // Permission is usually granted well after launch (onboarding) — by then
      // the launch-time token fetch may have found no APNs token yet. Retry now
      // that the user has decided (background; never blocks the caller).
      unawaited(_fetchToken());
      return PermissionOutcome.granted;
    }
    return PermissionOutcome.needsSettings;
  }

  /// Whether the OS will still show its own prompt.
  ///
  /// `notDetermined` is the only state where asking produces a dialog. Both
  /// platforms answer once and then never again, and on iOS asking anyway
  /// hands control to the plugin's settings-page detour.
  Future<bool> _canPrompt() async {
    try {
      final statuses = await AwesomeNotifications().getPermissionStatusList(
        permissions: const [NotificationPermission.Alert],
      );
      Log.debug('permission: notification status -> $statuses');
      return statuses[NotificationPermission.Alert] ==
          NotificationPermissionStatus.notDetermined;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'notification permission status');
      // Unknown: let the plugin try rather than dead-end on a guess.
      return true;
    }
  }

  /// Requests the **critical-alert** permission, which lets an EEW sound
  /// through silent mode and Do Not Disturb. Returns whether it is granted
  /// afterwards.
  ///
  /// Its own request because iOS grants it separately from ordinary
  /// notifications, and its own *check* afterwards because
  /// `requestPermissionToSendNotifications` answers "are notifications allowed
  /// at all", which is already true here — taking it as the result would report
  /// success no matter what the user chose.
  ///
  /// It can legitimately fail with no prompt and nothing to do about it in
  /// code: the permission is gated by the
  /// `com.apple.developer.usernotifications.critical-alerts` entitlement, which
  /// Apple grants per team on request, and it must be in the *provisioning
  /// profile* as well as in `Runner.entitlements`. When it does not land,
  /// [openSystemSettings] is the only remaining path.
  Future<PermissionOutcome> requestCritical() async {
    try {
      final answered = await AwesomeNotifications()
          .requestPermissionToSendNotifications(
            permissions: const [NotificationPermission.CriticalAlert],
          )
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () {
              Log.warning('permission: critical request never answered');
              return false;
            },
          );
      Log.info('permission: critical-alert request -> $answered');
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'critical-alert request');
    }
    final granted = await criticalAllowed();
    Log.info('permission: critical-alert granted = $granted');
    return granted
        ? PermissionOutcome.granted
        : PermissionOutcome.needsSettings;
  }

  /// Opens the OS notification settings for this app — the fallback when a
  /// permission cannot be granted from inside the app any more.
  Future<bool> openSystemSettings() async {
    Log.info('permission: opening notification settings');
    // Not awesome's `showNotificationConfigPage` — on iOS that returned
    // without navigating anywhere and without an error, which is how the
    // "Open Settings" button became the next thing that did nothing.
    return openNotificationSettingsPage();
  }
}
