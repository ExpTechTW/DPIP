/// The one launch whose startup waits: an iOS process the system started in
/// the background only to deliver the notify server's daily ping.
///
/// iOS launches an app that is not running to hand it a background push, and
/// when that launch connects the scene, `bootstrap` runs in full — calibrated
/// time, Firebase, the realtime stream, the status page, the launch's location
/// report and registrations, the home tab's weather — for a push that needs
/// none of it, on tens of thousands of phones in the same few minutes every
/// morning. The native side (`ios/Runner/PingLaunch.swift`) knows which launch
/// that was; `bootstrap` asks it first and, for that launch only, waits until
/// the app is first brought to the foreground, then starts up exactly as it
/// would have.
///
/// Nothing that has to work in the background lives behind the wait: iOS draws
/// the alerts from `aps`, and location reporting, the report heartbeat and the
/// Live Activities are native and start before Dart.
library;

import 'dart:async';
import 'dart:io';

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// See the library comment.
abstract final class PingLaunch {
  /// The channel `PingLaunch.swift` registers.
  static const MethodChannel channel = MethodChannel(
    'com.exptech.dpip/ping_launch',
  );

  /// The longest a startup is held.
  ///
  /// A safety net, not a schedule: the foreground releases it, and iOS
  /// suspends a process whose push has been answered long before this — a
  /// suspended process's timers wait with it, and run when it next does. So
  /// this only ever fires in a process something else keeps running, and then
  /// startup simply goes ahead as it does today. Holding by mistake is a
  /// frozen app; letting through by mistake is a launch's ordinary requests.
  static const Duration ceiling = Duration(seconds: 30);

  /// Waits while this is the ping's launch and the app has never been in the
  /// foreground; whether it waited.
  ///
  /// Completes at once on every other launch, off iOS, and whenever asking
  /// fails. Otherwise on whichever comes first: native seeing the app come
  /// forward, Flutter reporting it resumed, or [ceiling].
  static Future<bool> waitForForeground({
    MethodChannel channel = PingLaunch.channel,
    bool? isIOS,
    Duration ceiling = PingLaunch.ceiling,
  }) async {
    if (!(isIOS ?? Platform.isIOS)) return false;
    final resumed = Completer<String>();
    // A second witness: the view controller reports `resumed` only once the
    // scene is really active. (`inactive` it reports as soon as its view
    // appears, which a scene connected in the background does too.)
    final listener = AppLifecycleListener(
      onResume: () {
        if (!resumed.isCompleted) resumed.complete('resumed');
      },
    );
    final waited = Stopwatch()..start();
    try {
      final reason = await _hold(
        channel,
        resumed.future,
      ).timeout(ceiling, onTimeout: () => 'ceiling');
      if (reason == null) return false;
      Log.info(
        'launched for the ping push: startup held '
        '${waited.elapsed.inSeconds} s, released by $reason',
      );
      return true;
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'ping launch');
      return false;
    } on MissingPluginException {
      return false;
    } finally {
      listener.dispose();
    }
  }

  /// Null when this launch holds nothing; otherwise what let it go.
  ///
  /// Asked first, separately from the wait, so that on an ordinary launch a
  /// `resumed` arriving ahead of native's answer is never taken for a release.
  static Future<String?> _hold(
    MethodChannel channel,
    Future<String> resumed,
  ) async {
    if (await channel.invokeMethod<bool>('holds') != true) return null;
    return Future.any([
      channel.invokeMethod<void>('waitForForeground').then((_) => 'foreground'),
      resumed,
    ]);
  }
}
