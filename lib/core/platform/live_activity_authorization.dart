/// Whether the EEW's live presentation — the Live Activity on iOS 18+, the
/// Live Update on Android 16+ — is switched on for DPIP, the system page that
/// switches it, and the iOS push-to-start token, read once on demand.
///
/// On iOS the switch and the token also arrive on `LiveActivityTokens.stream`,
/// but that stream is single-subscription and `LiveActivityRegistration` is
/// its listener, so the permission page and the Developer page ask here
/// instead (`LiveActivityTokenPlugin`'s `isEnabled` and `pushToStartToken`).
/// On Android the answer is [LiveUpdateNotifier.capable] — the same one
/// `LiveUpdateRegistration` reports to the backend.
///
/// The app has no switch of its own for either: the system's are the ones
/// that decide, so every surface points the user there ([openSettings]).
library;

import 'dart:io' show Platform;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:flutter/services.dart';

/// Which live presentation a device has, so a surface can name it.
enum LivePresentation {
  /// iOS 18+: on the Lock Screen and in the Dynamic Island.
  liveActivities,

  /// Android 16+: a promoted notification in the status bar and shade.
  liveUpdate,
}

class LiveActivityAuthorization {
  LiveActivityAuthorization([
    MethodChannel? channel,
    LiveUpdateNotifier? liveUpdate,
  ]) : _channel =
           channel ??
           const MethodChannel('com.exptech.dpip/live_activity_authorization'),
       _liveUpdate = liveUpdate ?? LiveUpdateNotifier();

  final MethodChannel _channel;
  final LiveUpdateNotifier _liveUpdate;

  /// Whether this platform has the iOS switch at all. Overridable so a test
  /// on the host, where `Platform.isIOS` is false, can reach the iOS branch.
  bool get applies => Platform.isIOS;

  /// Which presentation this platform has; null where neither applies.
  /// Overridable for the same reason as [applies].
  LivePresentation? get presentation => applies
      ? LivePresentation.liveActivities
      : Platform.isAndroid
      ? LivePresentation.liveUpdate
      : null;

  /// True or false on iOS 18+ and Android 16+; null where it does not apply —
  /// iOS 17 and earlier, Android 15 and earlier — and when the platform did
  /// not answer. Null is never "off": a switch nobody could read must not be
  /// shown as one to turn on.
  Future<bool?> isEnabled() async {
    if (presentation == LivePresentation.liveUpdate) {
      return _liveUpdate.capable();
    }
    if (!applies) return null;
    try {
      return await _channel.invokeMethod<bool>('isEnabled');
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live activity isEnabled');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Opens the system page where the switch is; whether one opened.
  ///
  /// iOS has no link to the switch itself, only to the app's own page in
  /// Settings, where 即時動態 is one row; Android opens the most specific page
  /// it has ([LiveUpdateNotifier.openSettings]).
  Future<bool> openSettings() async {
    if (presentation == LivePresentation.liveUpdate) {
      final page = await _liveUpdate.openSettings();
      Log.info('live update: settings -> $page');
      return page != 'none';
    }
    return openAppSettingsPage();
  }

  /// The push-to-start token as lowercase hex, the form the backend gets; null
  /// where Live Activities do not apply, before iOS has issued one, and when
  /// the platform did not answer.
  Future<String?> pushToStartToken() async {
    if (!applies) return null;
    try {
      return await _channel.invokeMethod<String>('pushToStartToken');
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live activity pushToStartToken');
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
