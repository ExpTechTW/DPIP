/// The push entry point: the server's daily ping stops before anything, and
/// every real push still goes where it always went.
///
/// A ping that reached the Live Update or the ordinary alert path would put
/// work on eighty thousand phones at the same minute every day, so the ping
/// tests below count every platform message the entry point sends, on any
/// channel, and expect none.
library;

import 'package:awesome_notifications/awesome_notifications_platform_interface.dart';
import 'package:awesome_notifications_fcm/awesome_notifications_fcm.dart';
import 'package:dpip/app/push/push_entry.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_push.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/notifications/live_update/payload_vectors.dart';

const _awesome = MethodChannel('awesome_notifications');
const _liveUpdate = MethodChannel(LiveUpdateNotifier.channelName);

final _origin = DateTime.utc(2026, 11, 30, 8, 0, 5);
final _now = _origin.add(const Duration(seconds: 2));
final _zh = lookupAppLocalizations(const Locale('zh', 'TW'));

/// The ping as each platform delivers it: FCM's data map on Android, the
/// whole APNs `userInfo` on iOS — in every lifecycle awesome reports.
const _pings = <Map<String, dynamic>>[
  {'type': 'ping', 'createdLifeCycle': 'Terminated'},
  {'type': 'ping', 'createdLifeCycle': 'Background'},
  {'type': 'ping', 'createdLifeCycle': 'Foreground'},
  {
    'aps': {'content-available': 1},
    'type': 'ping',
    'createdLifeCycle': 'Background',
  },
];

/// An EEW alert as the backend sends it: an ordinary data push.
const _eew = <String, dynamic>{
  'createdLifeCycle': 'Background',
  'channel': 'eew_alert-important-v2',
  'title': '緊急地震速報',
  'body': '花蓮縣近海',
};

final class _FixedEstimator implements LiveUpdateLocalEstimator {
  @override
  Future<LiveUpdateLocalEstimate?> estimate(LiveUpdatePush push) async => (
    level: 3,
    arrival: push.report.originTime.add(const Duration(seconds: 20)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every channel a platform message went to, in order.
  late List<String> sent;
  late List<MethodCall> awesomeCalls;
  late List<MethodCall> liveUpdateCalls;

  setUp(() {
    sent = [];
    awesomeCalls = [];
    liveUpdateCalls = [];
    // awesome's own seam: on the macOS test host its default implementation
    // never touches the method channel at all.
    AwesomeNotificationsPlatform.operatingSystem = 'ios';
    AwesomeNotificationsPlatform.resetInstance();
    messenger.setMockMethodCallHandler(_awesome, (call) async {
      awesomeCalls.add(call);
      return call.method == 'createNewNotification' ? true : null;
    });
    messenger.setMockMethodCallHandler(_liveUpdate, (call) async {
      liveUpdateCalls.add(call);
      return 'posted';
    });
    messenger.allMessagesHandler = (channel, handler, message) {
      sent.add(channel);
      return handler?.call(message);
    };
  });

  tearDown(() {
    messenger.allMessagesHandler = null;
    messenger.setMockMethodCallHandler(_awesome, null);
    messenger.setMockMethodCallHandler(_liveUpdate, null);
    AwesomeNotificationsPlatform.operatingSystem = 'macos';
    AwesomeNotificationsPlatform.resetInstance();
  });

  FcmSilentData silent(Map<String, dynamic> data) =>
      FcmSilentData().fromMap(data)!;

  /// The real Live Update path, drawn on an Android notifier.
  Future<LiveUpdateOutcome?> realLiveUpdate(Map<String, dynamic> data) =>
      handleLiveUpdatePush(
        data,
        estimator: _FixedEstimator(),
        notifier: LiveUpdateNotifier(isAndroid: true),
        l10n: _zh,
        now: _now,
        clockOffset: Duration.zero,
      );

  group('the ping', () {
    test('sends nothing to any platform channel from onPushData', () async {
      for (final ping in _pings) {
        await onPushData(silent(ping));
      }
      expect(sent, isEmpty);
      expect(awesomeCalls, isEmpty);
      expect(liveUpdateCalls, isEmpty);
    });

    test('reaches neither the Live Update nor the ordinary path', () async {
      var liveUpdateAsked = 0;
      var ordinaryAsked = 0;
      for (final ping in _pings) {
        await routePushData(
          silent(ping),
          liveUpdate: (data) async {
            liveUpdateAsked++;
            return null;
          },
          ordinary: (_) async => ordinaryAsked++,
        );
      }
      expect(liveUpdateAsked, 0);
      expect(ordinaryAsked, 0);
    });

    test('creates nothing through onFcmSilentData either', () async {
      // The handler a NotificationService without one falls back to.
      for (final ping in _pings) {
        await onFcmSilentData(silent(ping));
      }
      expect(sent, isEmpty);
      expect(awesomeCalls, isEmpty);
    });

    test('beside a real field is still only a ping', () async {
      // Whatever else a ping one day carries, `type` decides — no real push
      // carries it, and nothing it carries is anything to draw.
      await onPushData(silent({..._eew, 'type': 'ping'}));
      expect(sent, isEmpty);
    });
  });

  group('every other push still goes where it went', () {
    test('a Live Update is drawn, and never as an ordinary alert', () async {
      var ordinaryAsked = 0;
      await routePushData(
        silent({
          'lu': vectorLu(
            'trem-local-nsspe',
            origin: _origin,
            eventId: '1150000123',
          ),
          'createdLifeCycle': 'Terminated',
        }),
        liveUpdate: realLiveUpdate,
        ordinary: (_) async => ordinaryAsked++,
      );

      expect(liveUpdateCalls.single.method, 'post');
      final args = liveUpdateCalls.single.arguments as Map<Object?, Object?>;
      expect(args['key'], 'trem:1150000123');
      expect(ordinaryAsked, 0);
      expect(awesomeCalls, isEmpty);
    });

    test(
      'an EEW silent push is asked of the Live Update, then shown',
      () async {
        final asked = <Map<String, dynamic>>[];
        await routePushData(
          silent(_eew),
          liveUpdate: (data) {
            asked.add(data);
            return realLiveUpdate(data);
          },
        );

        expect(asked.single['channel'], 'eew_alert-important-v2');
        expect(liveUpdateCalls, isEmpty);
        final created = awesomeCalls.where(
          (call) => call.method == 'createNewNotification',
        );
        expect(created, hasLength(1));
      },
    );

    test('onPushData shows an EEW silent push', () async {
      await onPushData(silent(_eew));

      expect(
        awesomeCalls.where((call) => call.method == 'createNewNotification'),
        hasLength(1),
      );
      expect(liveUpdateCalls, isEmpty);
    });

    test('a push whose type is anything else is not a ping', () async {
      for (final type in ['Ping', 'ping ', 'eew', '']) {
        awesomeCalls.clear();
        await onPushData(silent({..._eew, 'type': type}));
        expect(
          awesomeCalls.where((call) => call.method == 'createNewNotification'),
          hasLength(1),
          reason: type,
        );
      }
    });
  });
}
