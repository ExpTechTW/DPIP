/// The Dart half of the native boundary: what crosses the channel, on which
/// clock, and what comes back.
///
/// The Kotlin half reads the same map (`LiveUpdateSpecTest.kt`); the two are
/// kept in step by hand, so the field names are spelled out here rather than
/// derived.
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/live_update/live_update_card.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payload_vectors.dart';

final _origin = DateTime.utc(2026, 11, 28, 17, 48, 25);
final _now = _origin.add(const Duration(seconds: 2));

/// The shared vector [name] drawn as if the app estimated 3級 there, arriving
/// 20 s after origin.
LiveUpdatePresentation _present(String name) => presentLiveUpdate(
  LiveUpdatePush.parse(vectorLu(name, origin: _origin, eventId: 'e1'))!,
  lookupAppLocalizations(const Locale('zh', 'TW')),
  now: _now,
  local: (level: 3, arrival: _origin.add(const Duration(seconds: 20))),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(LiveUpdateNotifier.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('arguments', () {
    test('carry every decided field under the names Kotlin reads', () {
      final p = _present('trem-local-nsspe');
      final args = liveUpdateArguments(p, clockOffset: Duration.zero);

      expect(args['key'], 'trem:e1');
      final vector = payloadVectors.firstWhere(
        (v) => v['name'] == 'trem-local-nsspe',
      );
      expect(args['ts'], (vector['luPrefix'] as Map)['ts']);
      expect(args['title'], '緊急地震速報 #3');
      expect(args['subText'], 'TREM · 精度可用');
      expect(args['lines'], p.lines);
      expect(args['accent'], 0xFFFF0000);
      expect(args['maxMarkerColor'], 0xFFFF9600);
      expect(args['tile'], {
        'digit': '5',
        'suffix': '弱',
        'background': 0xFFFF9600,
        'foreground': 0xFF000000,
        'ringed': true,
      });
      expect(args['arrivedText'], '抵達');
      expect(args.containsKey('chipText'), isFalse);
      expect(args['channelName'], '地震速報即時動態');
      expect(args['channelDescription'], isNotEmpty);
    });

    test('carry the Android 17 metrics, value by value', () {
      final p = _present('trem-local-nsspe');
      final args = liveUpdateArguments(
        p,
        clockOffset: const Duration(seconds: 3),
      );
      final arrival = (p.chip as LiveUpdateCountdown).arrival;

      expect(args['metrics'], {
        'subText': 'TREM · 精度可用 · 臺東縣近海 M6.2',
        'critical': 1,
        'items': [
          {'label': '所在地・即時', 'text': '5弱'},
          {
            'label': '抵達',
            'countdownUntil': arrival.millisecondsSinceEpoch - 3000,
            'arrivedText': '抵達',
          },
          {'label': '最大預估', 'text': '5弱'},
        ],
      });
    });

    test('a fixed chip sends no countdown', () {
      final args = liveUpdateArguments(
        _present('trem-cancel'),
        clockOffset: Duration.zero,
      );
      expect(args['chipText'], '取消');
      expect(args.containsKey('countdownUntil'), isFalse);
      expect(args.containsKey('arrivedText'), isFalse);
    });

    test('an end is sent as ended, with no timeout', () {
      // The shared vector's cancel is an `e`, as the server sends one.
      final args = liveUpdateArguments(
        _present('trem-cancel'),
        clockOffset: Duration.zero,
      );
      expect(args['ended'], isTrue);
      expect(args.containsKey('timeoutAt'), isTrue);
      expect(args['timeoutAt'], isNull);
    });

    test('instants cross over on the device clock', () {
      final p = _present('cwa-alert');
      final arrival = (p.chip as LiveUpdateCountdown).arrival;

      // The device clock runs 3 s behind: calibrated − device = +3 s.
      final args = liveUpdateArguments(
        p,
        clockOffset: const Duration(seconds: 3),
      );

      expect(args['countdownUntil'], arrival.millisecondsSinceEpoch - 3000);
      expect(args['expiresAt'], p.expiresAt.millisecondsSinceEpoch - 3000);
      expect(args['timeoutAt'], p.timeoutAt!.millisecondsSinceEpoch - 3000);
      expect(args['ended'], isFalse);
    });
  });

  group('posting', () {
    test('sends the arguments and reads the outcome back', () async {
      MethodCall? received;
      messenger.setMockMethodCallHandler(channel, (call) async {
        received = call;
        return 'dismissed';
      });
      final p = _present('cwa-alert');

      final outcome = await LiveUpdateNotifier(isAndroid: true)
          .post(p, clockOffset: Duration.zero);

      expect(outcome, LiveUpdateOutcome.dismissed);
      expect(received?.method, 'post');
      expect(
        received?.arguments,
        liveUpdateArguments(p, clockOffset: Duration.zero),
      );
    });

    test('every native outcome has a Dart name', () {
      for (final wire in [
        'posted',
        'unsupported',
        'disabled',
        'notPromotable',
        'dismissed',
        'outdated',
        'expired',
      ]) {
        expect(LiveUpdateOutcome.fromWire(wire).wire, wire);
      }
      expect(LiveUpdateOutcome.fromWire('new'), LiveUpdateOutcome.failed);
      expect(LiveUpdateOutcome.fromWire(null), LiveUpdateOutcome.failed);
    });

    test('a native failure is an outcome, never a throw', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'invalid_spec');
      });

      expect(
        await LiveUpdateNotifier(isAndroid: true).availability(),
        LiveUpdateOutcome.failed,
      );
    });

    test('an engine without the channel is an outcome too', () async {
      expect(
        await LiveUpdateNotifier(isAndroid: true).availability(),
        LiveUpdateOutcome.failed,
      );
    });

    test('off Android nothing reaches a platform channel', () async {
      var invoked = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        invoked = true;
        return 'posted';
      });

      final notifier = LiveUpdateNotifier(isAndroid: false);
      expect(
        await notifier.post(_present('cwa-alert'), clockOffset: Duration.zero),
        LiveUpdateOutcome.unsupported,
      );
      expect(await notifier.availability(), LiveUpdateOutcome.unsupported);
      expect(invoked, isFalse);
    });
  });

  group('observer', () {
    test('reads the stored position', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'observer');
        return {'lat': 23.9820651, 'lng': 121.6067705};
      });
      expect(
        await LiveUpdateNotifier(isAndroid: true).observer(),
        const LatLng(23.9820651, 121.6067705),
      );
    });

    test('none stored, none read', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await LiveUpdateNotifier(isAndroid: true).observer(), isNull);
    });

    test('no channel or no Android is no position, never a throw', () async {
      expect(await LiveUpdateNotifier(isAndroid: true).observer(), isNull);
      messenger.setMockMethodCallHandler(channel, (call) async {
        fail('reached the channel off Android');
      });
      expect(await LiveUpdateNotifier(isAndroid: false).observer(), isNull);
    });
  });

  group('capable', () {
    test('posted is 1; notifications or promotion off is 0', () async {
      for (final (answer, expected) in [
        ('posted', true),
        ('disabled', false),
        ('notPromotable', false),
      ]) {
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'availability');
          return answer;
        });
        expect(
          await LiveUpdateNotifier(isAndroid: true).capable(),
          expected,
          reason: answer,
        );
      }
    });

    test('below Android 16, off Android, or no channel: no answer', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => 'unsupported',
      );
      expect(await LiveUpdateNotifier(isAndroid: true).capable(), isNull);
      expect(await LiveUpdateNotifier(isAndroid: false).capable(), isNull);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await LiveUpdateNotifier(isAndroid: true).capable(), isNull);
    });
  });

  group('openSettings', () {
    test('answers the page the native side opened', () async {
      final asked = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.method);
        return 'promotion';
      });
      expect(
        await LiveUpdateNotifier(isAndroid: true).openSettings(),
        'promotion',
      );
      expect(asked, ['openSettings']);
    });

    test('off Android, with no channel or a failing one: none', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        fail('reached the channel off Android');
      });
      expect(await LiveUpdateNotifier(isAndroid: false).openSettings(), 'none');
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'boom');
      });
      expect(await LiveUpdateNotifier(isAndroid: true).openSettings(), 'none');
      messenger.setMockMethodCallHandler(channel, null);
      expect(await LiveUpdateNotifier(isAndroid: true).openSettings(), 'none');
    });
  });

  group('cancel', () {
    test('names the notification by its key', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      await LiveUpdateNotifier(isAndroid: true)
          .cancel(liveUpdateKey(LiveUpdateSource.trem, 'e1'));

      expect(calls.single.method, 'cancel');
      expect(calls.single.arguments, 'trem:e1');
      expect(_present('trem-local-nsspe').key, calls.single.arguments);
    });

    test('off Android, with no channel or a failing one: no throw', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        fail('reached the channel off Android');
      });
      await LiveUpdateNotifier(isAndroid: false).cancel('trem:e1');
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'boom');
      });
      await LiveUpdateNotifier(isAndroid: true).cancel('trem:e1');
      messenger.setMockMethodCallHandler(channel, null);
      await LiveUpdateNotifier(isAndroid: true).cancel('trem:e1');
    });
  });
}
