import 'dart:async';
import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:awesome_notifications_fcm/awesome_notifications_fcm.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/alert_category.dart';
import 'package:dpip/core/notifications/channels/alert_volumes.dart';
import 'package:dpip/core/notifications/channels/notification_channel_registration.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/notifications/foreground_eew_announcement_gate.dart';
import 'package:dpip/core/notifications/notification_permissions.dart';
import 'package:dpip/core/notifications/notification_settings_link.dart';
import 'package:dpip/core/notifications/push/notification_taps.dart';
import 'package:dpip/core/notifications/push/ping_push.dart';
import 'package:dpip/core/notifications/push/push_content.dart';
import 'package:dpip/core/notifications/push/push_token.dart';
import 'package:dpip/core/notifications/test_notification_content.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';

/// Sets up push notifications.
///
/// `awesome_notifications_fcm` owns the remote-push transport (token + message
/// receipt) on both platforms, and `awesome_notifications` renders the rich
/// per-channel notification and routes taps. `firebase_messaging` is not a
/// dependency — see [_initMessaging].
///
/// Message flow: the backend sends **data** messages (`channel`/`id`/`title`/
/// `body`, or the same fields packed into a JSON `content` string — see
/// [contentFromData]). [onFcmSilentData] displays them via awesome so every
/// notification honours its channel; taps funnel through [NotificationTaps].
/// A `notification`-payload message in the background is displayed by the OS
/// directly, and on iOS the foreground presentation of a push sent straight to
/// APNs is decided by the app's own notification-centre delegate
/// (`NotificationDelegateProxy` in ios/Runner/AppDelegate.swift).
class NotificationService {
  NotificationService(
    this._settings, {
    ForegroundEewAnnouncementGate? foregroundEewGate,
    NotificationSettingsLink? settingsLink,
    Future<void> Function(FcmSilentData)? silentDataHandler,
    PlainChannels? plainChannels,
    AlertVolumes? alertVolumes,
    bool? isAndroid,
  }) : foregroundEewGate = foregroundEewGate ?? ForegroundEewAnnouncementGate(),
       settingsLink = settingsLink ?? NotificationSettingsLink(),
       _silentDataHandler = silentDataHandler ?? onFcmSilentData,
       _plainChannels = plainChannels ?? PlainChannels(),
       _isAndroid = isAndroid ?? Platform.isAndroid,
       _pushToken = PushTokenStore(_settings),
       alertVolumes =
           alertVolumes ?? AlertVolumes(_settings, isAndroid: isAndroid) {
    _foregroundEewGate = this.foregroundEewGate;
  }

  final SettingsStore _settings;

  final bool _isAndroid;

  /// What every data push is handed to, on whichever engine it arrives —
  /// [onFcmSilentData] unless the app wires one that reads a push of its own
  /// kind first (`app/push/push_entry.dart`, for the Android Live Update).
  ///
  /// Must be a top-level or static function marked
  /// `@pragma('vm:entry-point')`: awesome_notifications_fcm stores it as a
  /// callback handle and calls it on a background engine of its own when the
  /// app is not running.
  final Future<void> Function(FcmSilentData) _silentDataHandler;

  /// The link back into the app from iOS Settings → DPIP → Notifications.
  /// Requested here, alongside the permission it depends on; routed by the
  /// app layer, which owns the page it opens.
  final NotificationSettingsLink settingsLink;

  /// The Android channels under the plain keys FCM's own renderer looks up.
  final PlainChannels _plainChannels;

  /// The volume each alert category plays on (Android), and so the channel
  /// every alert this app posts itself goes to — [showTest]'s included.
  final AlertVolumes alertVolumes;

  /// Sequences foreground EEW speech before the notification channel sound.
  /// Background and terminated delivery bypass this object entirely.
  final ForegroundEewAnnouncementGate foregroundEewGate;

  /// The same gate, reachable from [onFcmSilentData].
  ///
  /// That function is a top-level entry point — awesome_notifications_fcm
  /// calls it with no service instance to reach — so the gate the visible
  /// monitor speaks through has to be published somewhere it can see. It stays
  /// null on the background isolate, which never runs this constructor and
  /// where nothing is speaking; the foreground branch there displays
  /// immediately when it is null, so a missing instance can only ever mean the
  /// warning arrives sooner, never later.
  static ForegroundEewAnnouncementGate? _foregroundEewGate;

  final PushTokenStore _pushToken;

  /// The last push token, or null before registration.
  String? get token => _pushToken.token;

  /// The token, each time a **different** one is stored — the first one
  /// included. The backend only learns a token from a location report, so a
  /// new one has to be reported; nothing else would until the device moved.
  Stream<String> get tokenChanges => _pushToken.changes;

  late final NotificationPermissions _permissions = NotificationPermissions(
    settingsLink: settingsLink,
    fetchToken: _pushToken.fetch,
  );

  /// Whether the OS has granted notification permission.
  Future<bool> isAllowed() => _permissions.isAllowed();

  /// Whether the critical-alert grant is a thing on this platform at all — see
  /// [NotificationPermissions.criticalApplies].
  bool get criticalApplies => _permissions.criticalApplies;

  /// Whether the **critical-alert** permission is granted — lets EEW override
  /// silent / Do-Not-Disturb (iOS; guarded by the app entitlement).
  Future<bool> criticalAllowed() => _permissions.criticalAllowed();

  /// Initializes channels, the tap listener, and the FCM/APNs transport. Call
  /// once at start-up; safe to await best-effort (a failure just means no push).
  Future<void> init() async {
    final (:channels, :replaced) = await NotificationChannelRegistration(
      _settings,
      _plainChannels,
      isAndroid: _isAndroid,
    ).register();
    // Only those whose replacement really exists now: one that could not be
    // created leaves its channel in use, and an alert must never be sent to a
    // channel that is not there.
    final present = await _plainChannels.replacementsPresent(replaced);
    alertVolumes.replaced = present.keys.toSet();
    // After the channels, so that the twins the routes name exist — though a
    // push is never moved to a twin that does not (`AlertVolumeRoutes.kt`).
    // On every start: the table lives natively, for pushes that arrive with
    // no engine, and a write that failed last time is repaired here.
    if (await alertVolumes.mirror()) {
      // Only now that pushes for a replaced channel go to its replacement: a
      // push naming it would otherwise be posted to a channel that is gone.
      await _plainChannels.retireReplaced(present);
    }
    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: NotificationTaps.onActionReceived,
      // Kept for operational visibility, not for one bug. `created` fires when
      // awesome accepts a notification and `displayed` when it reaches the
      // status bar, so the log answers "did the alert actually surface?" — the
      // question that matters most in an app whose reason to exist is alerts,
      // and the one that took five rebuilds to answer the last time it came up
      // because nothing recorded it.
      onNotificationCreatedMethod: onNotificationCreated,
      onNotificationDisplayedMethod: onNotificationDisplayed,
    );
    await _initMessaging(channels);
    // Every launch, not only on a fresh grant: an install that allowed
    // notifications before this existed never passes through
    // [requestPermission] again.
    unawaited(settingsLink.provide());
  }

  /// One line per launch saying whether push actually came up.
  ///
  /// Push is the app's reason to exist and every one of its failures is silent:
  /// a channel the OS rejected, a permission never granted, a token that never
  /// arrived — the app looks identical in all of them and simply never rings.
  /// Printed after the token settles rather than at the end of [init], because
  /// the token is fetched in the background and a line without it would say
  /// "ready" before the one thing that can still be missing is known.
  void _logStartup({required int channels, required int rejected}) {
    final stored = token;
    final kind = Platform.isIOS ? 'APNs' : 'FCM';
    final tokenText = stored == null
        ? 'MISSING — this device cannot be reached'
        : kDebugMode
        ? '$kind $stored'
        // Enough to tell two devices apart and to match against the backend,
        // without putting the whole addressable identifier in a shared log.
        : '$kind …${stored.substring(stored.length - 8)} (${stored.length})';
    final channelText = rejected == 0
        ? '$channels ok'
        : '${channels - rejected}/$channels ok, $rejected REJECTED';
    Log.info(
      'push: ${stored == null ? 'DEGRADED' : 'ready'} · '
      '${Platform.isIOS ? 'iOS' : 'Android'} · '
      'channels $channelText · token $tokenText',
    );
  }

  /// Requests ordinary notification permission. Call from a screen (e.g.
  /// onboarding), not at launch. Does not ask for the critical alert — that is
  /// [requestCritical].
  Future<PermissionOutcome> requestPermission() => _permissions.request();

  /// Requests the **critical-alert** permission, which lets an EEW sound
  /// through silent mode and Do Not Disturb. Returns whether it is granted
  /// afterwards.
  Future<PermissionOutcome> requestCritical() => _permissions.requestCritical();

  /// Opens the OS notification settings for this app — the fallback when a
  /// permission cannot be granted from inside the app any more.
  Future<bool> openSystemSettings() => _permissions.openSystemSettings();

  /// Posts [channelKey]'s sample alert locally, so the user can hear and see
  /// what that channel actually does on this device.
  ///
  /// Local, not a round-trip through the backend: the thing being tested is the
  /// last hop — the channel's sound, its importance, whether the OS lets it
  /// through — and that hop is identical whether the notification came from
  /// APNs or from here. Asking the server would only add a way for the test to
  /// fail for a reason that has nothing to do with the answer.
  ///
  /// Returns false when the channel has no sample or the OS refused it.
  ///
  /// Two behaviours are deliberate rather than accidental:
  ///
  /// * **It rings for real.** A channel with `criticalAlerts` overrides the
  ///   silent switch and Do Not Disturb, at a volume the user does not control.
  ///   Nothing here softens that, because a test that is quieter than the real
  ///   alert answers the wrong question. The page warns before the tap instead.
  /// * **Tapping it navigates**, through the same [NotificationTaps] route
  ///   table as a real alert — so the test covers the tap as well, and the user
  ///   lands wherever the real one would have taken them.
  ///
  /// Posted to the channel the user's volume choice picks
  /// ([AlertVolumes.channelKeyFor]) — the one a real push for [channelKey]
  /// would be moved to — so the test plays on the volume the real alert will.
  Future<bool> showTest(String channelKey) async {
    final content = testNotificationContent(
      channelKey,
      postTo: alertVolumes.channelKeyFor(channelKey),
      android: _isAndroid,
    );
    if (content == null) return false;
    try {
      return await AwesomeNotifications().createNotification(content: content);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'test notification for $channelKey');
      return false;
    }
  }

  Future<void> _initMessaging(({int total, int rejected}) channels) async {
    // Push belongs to awesome_notifications_fcm, on both platforms.
    //
    // `awesome_notifications` handles local notifications only — its own source
    // says so: "we do not chain to a previously-installed delegate … FCM is
    // handled by awesome_notifications_fcm". Without that companion the remote
    // path has no owner: on iOS a server push reached awesome's willPresent,
    // was claimed as its own (the payload's `content` key is awesome's model
    // format) and then had nothing to display it with, so the foreground went
    // silent and blank.
    //
    // `firebase_messaging` is gone: upstream says the two must not coexist, and
    // everything it was still doing here has an equivalent above — the two
    // token handlers replace its refresh stream and its launch-time fetch, and
    // the foreground presentation it configured is now decided by this app's
    // own notification-centre delegate (see AppDelegate).
    await AwesomeNotificationsFcm().initialize(
      onFcmTokenHandle: (token) => _pushToken.store(token, isApns: false),
      onNativeTokenHandle: (token) => _pushToken.store(token, isApns: true),
      onFcmSilentDataHandle: _silentDataHandler,
      debug: kDebugMode,
    );
    unawaited(
      _pushToken.fetch().whenComplete(
        () =>
            _logStartup(channels: channels.total, rejected: channels.rejected),
      ),
    );
  }

  /// Submits a debug monitor warning through the same foreground EEW gate as
  /// an FCM message. The caller is compile-time gated by the demo sound flag;
  /// this guard also makes an accidental release call inert.
  Future<void> showDebugEewWarning({
    required String title,
    required String body,
  }) async {
    if (!kDebugMode) return;
    final channelKey = alertVolumes.channelKeyFor('eew_alert-important-v2');
    await foregroundEewGate.submit(() async {
      final created = await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: 570057,
          channelKey: channelKey,
          title: title,
          body: body,
          wakeUpScreen: true,
          // As every alert does now: Alarm on the alarm volume, else none.
          category: alertCategoryFor(channelKey, android: _isAndroid),
          payload: const {
            'channel': 'eew_alert-important-v2',
            'id': 'demo-monitor-sound',
          },
        ),
      );
      if (!created) {
        Log.warning(
          'monitor demo warning was rejected — notification permission or '
          'channel settings may be disabled',
        );
      }
    });
  }
}

/// Fires when awesome accepts a notification, before it is shown.
@pragma('vm:entry-point')
Future<void> onNotificationCreated(ReceivedNotification notification) async {
  Log.debug(
    'notif created: id=${notification.id} channel=${notification.channelKey} '
    'lifecycle=${notification.createdLifeCycle}',
  );
}

/// Fires when a notification actually reaches the status bar.
@pragma('vm:entry-point')
Future<void> onNotificationDisplayed(ReceivedNotification notification) async {
  Log.debug(
    'notif displayed: id=${notification.id} channel=${notification.channelKey} '
    'lifecycle=${notification.displayedLifeCycle}',
  );
}

/// Draws a push that arrived through awesome_notifications_fcm.
///
/// **Deliberately does not call `AwesomeNotifications().initialize`.** It used
/// to, once per push, and that is what Play's ANR reports were: the native side
/// takes `initialize` on the platform main thread and rewrites its defaults
/// through `SQLitePrimitivesDB` (`getReadableDatabase`, `remove`) plus every
/// channel, however little changed. Nothing here needs it, checked against the
/// 0.12.1 sources on both platforms:
///
/// - the background entry point (`silentPushBackgroundMain`) already calls
///   `WidgetsFlutterBinding.ensureInitialized()`, so platform channels work;
/// - the native plugin instance is created when the engine attaches, not by
///   `initialize`, and `createNotification` checks nothing but notification
///   permission (Android) or nothing at all (iOS);
/// - channels live in the OS and in awesome's persisted store, and its
///   `DefaultsManager` restores the default icon and callback handles from disk
///   when a fresh process first touches it;
/// - the time-zone identifiers `initialize` fetches are read only by scheduled
///   notifications, and this app schedules none.
///
/// The official awesome_notifications_fcm example does not call it in its
/// silent handler either. If the plugin is upgraded, re-run the device check:
/// a push in the foreground, in the background, and with the process killed.
///
/// The terminated case goes through `createNotificationFromJsonData` rather
/// than a hand-built [NotificationContent]: at that point there is no engine
/// state to rely on, and the payload is already in awesome's own wire format
/// (the server sends a `content` object with `channelKey`), so handing it over
/// whole is both shorter and closer to what the sender meant. Only its id is
/// rewritten first — see [jsonDataWithNotificationId].
@pragma('vm:entry-point')
Future<void> onFcmSilentData(FcmSilentData silentData) async {
  final data = silentData.data;
  // The server's daily ping is for APNs and FCM, not for this app: never a
  // notification — a terminated app's would otherwise go to awesome below.
  if (isPingPush(data)) {
    Log.debug('push: ping, ignored');
    return;
  }
  if (data == null || data.isEmpty) return;

  if (silentData.createdLifeCycle == NotificationLifeCycle.Terminated) {
    final created = await AwesomeNotifications().createNotificationFromJsonData(
      jsonDataWithNotificationId(data.cast<String, dynamic>()),
    );
    // awesome reports every rejection on this path as a bare `false` — an
    // invalid payload, an unknown channel, a refused permission — and with the
    // app not running nothing else would ever say the push was lost.
    if (!created) {
      Log.warning('push: terminated-app notification was not created');
    }
    return;
  }

  final content = contentFromData(data.cast<String, dynamic>());
  if (content == null) return;

  Future<void> display() =>
      AwesomeNotifications().createNotification(content: content);

  // A foreground EEW is the one case that waits: the visible monitor may be
  // speaking the estimated intensity, and the channel's warning sound must not
  // talk over it. Every other lifecycle and every other channel displays
  // straight away, and the gate's own timeout bounds this one.
  final gate = NotificationService._foregroundEewGate;
  if (gate != null &&
      silentData.createdLifeCycle == NotificationLifeCycle.Foreground &&
      (content.channelKey?.startsWith('eew') ?? false)) {
    await gate.submit(display);
    return;
  }
  await display();
}
