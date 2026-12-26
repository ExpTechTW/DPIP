/// Signing in on a web page the app itself cannot read.
///
/// - **iOS:** `ASWebAuthenticationSession`.
/// - **Android:** a Custom Tab. The answer comes back as an intent to
///   `OAuthCallbackActivity`, which hands it to `MainActivity`.
///
/// Never an embedded web view: the app could then read what the user types,
/// and the user could not see which site they are typing it into (RFC 8252).
library;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/services.dart';

/// No browser could show the page.
class WebAuthUnavailable implements Exception {
  const WebAuthUnavailable();
}

/// Shows a sign-in page and waits for it to answer.
abstract class WebAuth {
  /// Opens [page] and returns the callback URL it ends on, or null when the
  /// user closed it. [callbackScheme] is the scheme that callback uses.
  ///
  /// Throws [WebAuthUnavailable] when nothing could show the page.
  Future<Uri?> authenticate(Uri page, {required String callbackScheme});

  /// A callback that started the app, at most once.
  ///
  /// Android only: with little memory it ends the app while the user is in the
  /// browser or reading the mail, and the answer then arrives at a new process
  /// where nobody is waiting for it.
  Future<Uri?> takeLaunchCallback();
}

/// [WebAuth] over the app's own platform channel.
class PlatformWebAuth implements WebAuth {
  const PlatformWebAuth({
    this._channel = const MethodChannel('com.exptech.dpip/web_auth'),
  });

  final MethodChannel _channel;

  @override
  Future<Uri?> authenticate(Uri page, {required String callbackScheme}) async {
    try {
      return _parse(
        await _channel.invokeMethod<String>('authenticate', {
          'url': '$page',
          'callbackScheme': callbackScheme,
        }),
      );
    } on PlatformException catch (error) {
      Log.warning('web auth: failed (${error.code}: ${error.message})');
      throw const WebAuthUnavailable();
    } on MissingPluginException {
      // A hot restart onto a build without this channel; only a full rebuild
      // brings the platform side in.
      Log.warning('web auth: no platform side');
      throw const WebAuthUnavailable();
    }
  }

  @override
  Future<Uri?> takeLaunchCallback() async {
    try {
      return _parse(await _channel.invokeMethod<String>('takeLaunchCallback'));
    } on PlatformException catch (error) {
      Log.warning('web auth: launch callback unavailable (${error.code})');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Uri? _parse(String? url) => url == null ? null : Uri.tryParse(url);
}
