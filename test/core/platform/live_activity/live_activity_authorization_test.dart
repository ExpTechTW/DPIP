/// The one-shot read of the live presentation's switch — Live Activities on
/// iOS, the Live Update on Android — and the trip to it. Its rule worth
/// pinning is that a switch nobody could read comes back null — "nothing to
/// show" — and never false, which the permission page would render as a
/// switch to go and turn on.
library;

import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('com.exptech.dpip/live_activity_authorization');

/// The iOS branch, reachable on the host. Built on the real channel name, so
/// a rename on either side fails here rather than on a device.
class _OnIos extends LiveActivityAuthorization {
  _OnIos() : super(_channel);

  @override
  bool get applies => true;
}

const _liveUpdateChannel = MethodChannel(LiveUpdateNotifier.channelName);

/// The Android branch, reachable on the host, over the Live Update channel.
class _OnAndroid extends LiveActivityAuthorization {
  _OnAndroid()
    : super(
        _channel,
        LiveUpdateNotifier(channel: _liveUpdateChannel, isAndroid: true),
      );

  @override
  bool get applies => false;

  @override
  LivePresentation? get presentation => LivePresentation.liveUpdate;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    messenger.setMockMethodCallHandler(_liveUpdateChannel, null);
  });

  void answer(Object? Function(MethodCall call) handler) => messenger
      .setMockMethodCallHandler(_channel, (call) async => handler(call));

  test('where it does not apply, the platform is not asked', () async {
    var asked = false;
    answer((_) {
      asked = true;
      return true;
    });

    // The host is neither iOS nor Android, so this is the Android answer too.
    expect(await LiveActivityAuthorization(_channel).isEnabled(), isNull);
    expect(asked, isFalse);
  });

  test('the switch is passed through, on and off', () async {
    final methods = <String>[];
    var on = true;
    answer((call) {
      methods.add(call.method);
      return on;
    });

    expect(await _OnIos().isEnabled(), isTrue);
    on = false;
    expect(await _OnIos().isEnabled(), isFalse);
    expect(methods, ['isEnabled', 'isEnabled']);
  });

  test('below iOS 18 the native side answers nil, which stays null', () async {
    answer((_) => null);

    expect(await _OnIos().isEnabled(), isNull);
  });

  test('the push-to-start token is read on demand, never off-iOS', () async {
    final methods = <String>[];
    String? token = 'ab01';
    answer((call) {
      methods.add(call.method);
      return token;
    });

    expect(await _OnIos().pushToStartToken(), 'ab01');
    token = null;
    expect(await _OnIos().pushToStartToken(), isNull);
    expect(methods, ['pushToStartToken', 'pushToStartToken']);

    expect(
      await LiveActivityAuthorization(_channel).pushToStartToken(),
      isNull,
    );
    expect(methods, hasLength(2));

    answer((_) => throw PlatformException(code: 'boom'));
    expect(await _OnIos().pushToStartToken(), isNull);
    messenger.setMockMethodCallHandler(_channel, null);
    expect(await _OnIos().pushToStartToken(), isNull);
  });

  group('Android: the Live Update', () {
    test('is what the backend is told: on, off, or not applicable', () async {
      final asked = <String>[];
      var availability = 'posted';
      messenger.setMockMethodCallHandler(_liveUpdateChannel, (call) async {
        asked.add(call.method);
        return availability;
      });

      expect(_OnAndroid().presentation, LivePresentation.liveUpdate);
      expect(await _OnAndroid().isEnabled(), isTrue);
      // Notifications off, the channel blocked, or promotion off.
      for (final off in ['disabled', 'notPromotable']) {
        availability = off;
        expect(await _OnAndroid().isEnabled(), isFalse, reason: off);
      }
      availability = 'unsupported';
      expect(await _OnAndroid().isEnabled(), isNull);
      expect(asked, everyElement('availability'));
    });

    test('opens the page the native side picks, and says if none', () async {
      var page = 'promotion';
      final asked = <String>[];
      messenger.setMockMethodCallHandler(_liveUpdateChannel, (call) async {
        asked.add(call.method);
        return page;
      });

      expect(await _OnAndroid().openSettings(), isTrue);
      page = 'none';
      expect(await _OnAndroid().openSettings(), isFalse);
      expect(asked, ['openSettings', 'openSettings']);
    });
  });

  test('iOS opens the app page in Settings, where the switch is', () async {
    const settings = MethodChannel('flutter.baseflow.com/permissions/methods');
    final asked = <String>[];
    messenger.setMockMethodCallHandler(settings, (call) async {
      asked.add(call.method);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(settings, null));

    expect(_OnIos().presentation, LivePresentation.liveActivities);
    expect(await _OnIos().openSettings(), isTrue);
    expect(asked, ['openAppSettings']);
  });

  test('a failed or missing channel is unknown, not off', () async {
    answer((_) => throw PlatformException(code: 'boom'));
    expect(await _OnIos().isEnabled(), isNull);

    // No handler at all: an older build without the native method.
    messenger.setMockMethodCallHandler(_channel, null);
    expect(await _OnIos().isEnabled(), isNull);
  });
}
