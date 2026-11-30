/// The ping launch's hold: every launch but the one goes straight through,
/// and the one is let go by the first sign of the foreground, or the ceiling.
///
/// A launch held by mistake is a frozen app, so most of these are about
/// letting go: an answer of no, an unanswerable question, and each of the
/// three releases.
library;

import 'dart:async';

import 'package:dpip/core/platform/ping_launch.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('com.exptech.dpip/ping_launch');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> calls;

  /// Native's answer to `holds`.
  late bool holds;

  /// Native's answer to `waitForForeground`, given at [release].
  late Completer<void> foreground;

  void release() => foreground.complete();

  /// [state] as the engine reports it, through the lifecycle channel — which
  /// is what steps the binding through every state in between.
  Future<void> lifecycle(AppLifecycleState state) async {
    await messenger.handlePlatformMessage(
      SystemChannels.lifecycle.name,
      SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
      (_) {},
    );
  }

  setUp(() async {
    calls = [];
    holds = false;
    foreground = Completer<void>();
    // In the background, as the ping's launch is.
    await lifecycle(AppLifecycleState.paused);
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      if (call.method == 'holds') return holds;
      if (call.method == 'waitForForeground') {
        await foreground.future;
        return null;
      }
      throw MissingPluginException();
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(_channel, null);
    await lifecycle(AppLifecycleState.resumed);
  });

  test('is the channel PingLaunch.swift registers', () {
    expect(PingLaunch.channel.name, _channel.name);
  });

  test('off iOS nothing is asked and nothing waits', () async {
    expect(await PingLaunch.waitForForeground(isIOS: false), isFalse);
    expect(calls, isEmpty);
  });

  test('every launch native does not hold goes straight through', () async {
    expect(await PingLaunch.waitForForeground(isIOS: true), isFalse);
    expect(calls, ['holds']);
  });

  test('a resumed ahead of native saying no is not a release', () async {
    // An ordinary cold launch: the view can report `resumed` before native's
    // answer arrives. That must not read as a ping launch let go.
    final answered = Completer<bool>();
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      return answered.future;
    });
    final waiting = PingLaunch.waitForForeground(isIOS: true);
    await Future<void>.delayed(Duration.zero);

    await lifecycle(AppLifecycleState.resumed);
    answered.complete(false);
    expect(await waiting, isFalse);
    expect(calls, ['holds']);
  });

  test('the ping launch waits until native sees the foreground', () async {
    holds = true;
    var done = false;
    final waiting = PingLaunch.waitForForeground(isIOS: true)
        .whenComplete(() => done = true);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(done, isFalse);

    release();
    expect(await waiting, isTrue);
  });

  test('Flutter reporting resumed lets it go as well', () async {
    holds = true;
    final waiting = PingLaunch.waitForForeground(isIOS: true);
    await Future<void>.delayed(Duration.zero);

    await lifecycle(AppLifecycleState.resumed);
    expect(await waiting, isTrue);
  });

  test('inactive alone does not: a scene connected in the background '
      'reports it too', () async {
    holds = true;
    var done = false;
    final waiting = PingLaunch.waitForForeground(isIOS: true)
        .whenComplete(() => done = true);
    await Future<void>.delayed(Duration.zero);

    await lifecycle(AppLifecycleState.inactive);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(done, isFalse);

    release();
    expect(await waiting, isTrue);
  });

  test('the ceiling lets it go if nothing else does', () async {
    holds = true;
    expect(
      await PingLaunch.waitForForeground(
        isIOS: true,
        ceiling: const Duration(milliseconds: 30),
      ),
      isTrue,
    );
  });

  test('a question native cannot answer never holds', () async {
    messenger.setMockMethodCallHandler(_channel, null);
    expect(await PingLaunch.waitForForeground(isIOS: true), isFalse);

    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => throw PlatformException(code: 'broken'),
    );
    expect(await PingLaunch.waitForForeground(isIOS: true), isFalse);
  });

  test(
    'a native side that never answers is outlasted by the ceiling',
    () async {
      messenger.setMockMethodCallHandler(
        _channel,
        (call) => Completer<Object?>().future,
      );
      expect(
        await PingLaunch.waitForForeground(
          isIOS: true,
          ceiling: const Duration(milliseconds: 30),
        ),
        isTrue,
      );
    },
  );
}
