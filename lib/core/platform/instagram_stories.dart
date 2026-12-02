import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum InstagramStoriesMode { sticker, background }

enum InstagramStoriesAvailability { available, unavailable, unknown }

enum InstagramStoriesHandoff { opened, unavailable, failed }

abstract final class InstagramStories {
  static const _channel = MethodChannel('com.exptech.dpip/instagram_stories');

  static const _internal = bool.fromEnvironment(
    'DPIP_INSTAGRAM_STORIES_INTERNAL',
  );

  @visibleForTesting
  static bool debugEnabled = false;

  static bool get isEnabled =>
      (_internal || (kDebugMode && debugEnabled)) &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static Future<InstagramStoriesAvailability> availability(
    InstagramStoriesMode mode,
  ) async {
    if (!isEnabled) return InstagramStoriesAvailability.unavailable;
    try {
      return switch (await _channel.invokeMethod<bool>(
        'isAvailable',
        mode.name,
      )) {
        true => InstagramStoriesAvailability.available,
        false => InstagramStoriesAvailability.unavailable,
        null => InstagramStoriesAvailability.unknown,
      };
    } on MissingPluginException {
      return InstagramStoriesAvailability.unknown;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'Checking Instagram Stories availability');
      return InstagramStoriesAvailability.unknown;
    }
  }

  /// Opens the Stories editor with the already encoded PNG.
  /// Returns null if the caller invalidates the export before the handoff.
  static Future<InstagramStoriesHandoff?> sharePng(
    Uint8List png, {
    required InstagramStoriesMode mode,
    required bool dark,
    required bool Function() isCurrent,
  }) async {
    if (!isEnabled) return InstagramStoriesHandoff.unavailable;
    if (!isCurrent()) return null;
    final args = {'mode': mode.name, 'png': png, 'dark': dark};
    try {
      final Object payload;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final token = await _channel.invokeMethod<String>('preparePng', args);
        if (token == null) return InstagramStoriesHandoff.failed;
        if (!isCurrent()) {
          await _channel.invokeMethod<bool>('discardPng', token);
          return null;
        }
        payload = token;
      } else {
        payload = args;
      }
      final opened = await _channel.invokeMethod<bool>('sharePng', payload);
      return opened == true
          ? InstagramStoriesHandoff.opened
          : InstagramStoriesHandoff.failed;
    } on PlatformException catch (error) {
      if (error.code != 'instagram_unavailable') rethrow;
      return InstagramStoriesHandoff.unavailable;
    }
  }
}
