/// This device's push token: fetched, stored, and announced when it changes.
library;

import 'dart:async';
import 'dart:io';

import 'package:awesome_notifications_fcm/awesome_notifications_fcm.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/services.dart';

/// Keeps the one push token the backend knows this device by.
class PushTokenStore {
  PushTokenStore(this._settings);

  final SettingsStore _settings;

  /// The last push token, or null before registration.
  String? get token => _settings.getString(SettingKeys.pushToken);

  final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// The token, each time a **different** one is stored — the first one
  /// included.
  Stream<String> get changes => _changes.stream;

  /// The one place [SettingKeys.pushToken] is written — the identifier every
  /// backend registration call (`/v2/location`, `/v2/notify`) keys on.
  ///
  /// Tokens arrive from three directions — awesome_notifications_fcm's two
  /// handlers and the launch-time [fetch] — and the two kinds are **not
  /// interchangeable**: the backend keys on the raw APNs token on iOS and the
  /// FCM registration token on Android. Registering the wrong one is not a
  /// loud failure; it was measured to 202 on the write and then 401 on every
  /// later lookup, which reads as "push is broken" with no clue why. (The
  /// legacy app stored only the APNs token on iOS for this reason, in
  /// `fcm.dart`.)
  ///
  /// So every writer states which kind it holds and this decides, instead of
  /// each caller repeating a platform test — the version that did not repeat
  /// it let iOS overwrite a good APNs token with an FCM one seconds later.
  Future<void> store(String token, {required bool isApns}) async {
    if (token.isEmpty) return;
    if (isApns != Platform.isIOS) return;
    final changed = token != this.token;
    await _settings.setString(SettingKeys.pushToken, token);
    Log.debug('Push token stored (${isApns ? 'APNs' : 'FCM'})');
    if (changed) {
      Log.info('push token changed');
      _changes.add(token);
    }
  }

  /// The APNs device token, read from the iOS side that receives it.
  static const _apns = MethodChannel('com.exptech.dpip/apns_token');

  /// Fetches this platform's push token and hands it to [store].
  ///
  /// On iOS that is the raw APNs device token, read from the app delegate
  /// (`ApnsTokenPlugin`) and polled for a few seconds, because iOS hands it
  /// over a moment after launch. On Android it is the FCM registration token.
  /// Best-effort: a failure leaves the token unset until a notification grant
  /// fetches it again or one of awesome_notifications_fcm's token handlers
  /// supplies it.
  Future<void> fetch() async {
    try {
      if (Platform.isIOS) {
        // iOS hands the token to the app delegate whenever it finishes
        // registering, which is usually a moment after launch. `onNativeTokenHandle`
        // delivers it too, but only if it fires — and a token that never
        // arrives is silent: the backend keeps the device on file and simply
        // stops being able to reach it. Polling the native side closes that
        // hole without another SDK in between.
        for (var attempt = 0; attempt < 5; attempt++) {
          final token = await _apns.invokeMethod<String>('token');
          if (token != null) {
            await store(token, isApns: true);
            return;
          }
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        Log.warning(
          'APNs token still unavailable — push cannot reach this device',
        );
        return;
      }
      await store(
        await AwesomeNotificationsFcm().requestFirebaseAppToken(),
        isApns: false,
      );
    } catch (error, stackTrace) {
      // On Android this is FCM registration failing, usually the app's signing
      // SHA-1 not being registered in the Firebase console.
      Log.handle(error, stackTrace, 'push token');
    }
  }
}
