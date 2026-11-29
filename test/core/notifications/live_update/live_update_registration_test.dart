/// The Android Live Update report: the (push token, capability) pair reaches
/// the notify backend once, again after six hours or any change, never before
/// the device is registered, and with the answers handled as the iOS Live
/// Activity report handles them — except that a failure is retried once.
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:dpip/core/notifications/live_update/live_update_registration.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Sent = ({String token, bool enabled});

DioException _status(int code) => DioException(
  requestOptions: RequestOptions(path: '/'),
  response: Response<void>(
    requestOptions: RequestOptions(path: '/'),
    statusCode: code,
  ),
);

DioException get _noAnswer => DioException(
  requestOptions: RequestOptions(path: '/'),
  type: DioExceptionType.connectionTimeout,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsStore settings;
  late String? token;
  late bool registered;
  late bool? capable;
  late List<_Sent> sent;
  late List<Object> failures;
  late DateTime now;
  late LiveUpdateRegistration registration;

  LiveUpdateRegistration create({
    Future<void> Function(String token, bool enabled)? report,
  }) => LiveUpdateRegistration(
    settings: settings,
    token: () => token,
    registered: () => registered,
    capable: () async => capable,
    report:
        report ??
        (t, e) async {
          sent.add((token: t, enabled: e));
          if (failures.isNotEmpty) throw failures.removeAt(0);
        },
    now: () => now,
  );

  setUp(() {
    settings = SettingsStore.inMemory();
    token = 'push-token-a';
    registered = true;
    capable = true;
    sent = [];
    failures = [];
    now = DateTime.utc(2026, 11, 29, 12);
    registration = create();
  });

  tearDown(() => registration.dispose());

  /// Starts it and lets the launch pass finish.
  Future<void> start() async {
    registration.start();
    await pumpEventQueue();
  }

  test('nothing is reported before start', () async {
    await registration.ensure('resume');
    expect(sent, isEmpty);
  });

  test('start reports the launch once', () async {
    await start();
    expect(sent, [(token: 'push-token-a', enabled: true)]);

    registration.start();
    await registration.ensure('resume');
    expect(sent, hasLength(1));
  });

  test('a device that cannot is reported as 0', () async {
    capable = false;
    await start();
    expect(sent, [(token: 'push-token-a', enabled: false)]);
  });

  test('below Android 16, or with no push token, nothing is sent', () async {
    capable = null;
    await start();
    expect(sent, isEmpty);

    capable = true;
    token = null;
    await registration.ensure('resume');
    expect(sent, isEmpty);

    token = 'push-token-a';
    await registration.ensure('push token changed');
    expect(sent, hasLength(1));
  });

  test('a change of the capability or the token is reported at once', () async {
    await start();
    capable = false;
    await registration.ensure('resume');
    token = 'push-token-b';
    await registration.ensure('push token changed');
    expect(sent, [
      (token: 'push-token-a', enabled: true),
      (token: 'push-token-a', enabled: false),
      (token: 'push-token-b', enabled: false),
    ]);
  });

  test(
    'each return re-reads the switches, and reports only a change',
    () async {
      // Every resume asks again (notifications, the Live Update channel,
      // promotion — all inside `capable`); only a different answer costs a
      // request.
      await start();
      await registration.ensure('resume');
      await registration.ensure('resume');
      expect(sent, hasLength(1));

      // Turned off in the system settings while away.
      capable = false;
      await registration.ensure('resume');
      await registration.ensure('resume');
      expect(sent, [
        (token: 'push-token-a', enabled: true),
        (token: 'push-token-a', enabled: false),
      ]);

      capable = true;
      await registration.ensure('resume');
      await registration.ensure('resume');
      expect(sent, hasLength(3));
      expect(sent.last.enabled, isTrue);
    },
  );

  test('an unchanged report is repeated after six hours, not before', () async {
    await start();
    now = now.add(const Duration(hours: 5, minutes: 59));
    await registration.ensure('resume');
    expect(sent, hasLength(1));
    now = now.add(const Duration(minutes: 1));
    await registration.ensure('device registered');
    expect(sent, hasLength(2));
  });

  test('the token is not stored, only a hash, apart from iOS', () async {
    await start();
    final stored = settings.getString(SettingKeys.liveUpdateReportedHash);
    expect(stored, isNotNull);
    expect(stored, isNot(contains('push-token-a')));
    expect(settings.getInt(SettingKeys.liveUpdateReportedAtMs), isNotNull);
    expect(settings.getString(SettingKeys.liveActivityReportedHash), isNull);
  });

  test('nothing is sent before the device is registered', () async {
    registered = false;
    await start();
    await registration.ensure('resume');
    expect(sent, isEmpty);

    // The location report that registers it triggers another pass.
    registered = true;
    await registration.ensure('device registered');
    expect(sent, [(token: 'push-token-a', enabled: true)]);
  });

  test('204 is remembered: no resend inside six hours', () async {
    await start();
    for (final reason in ['resume', 'device registered', 'resume']) {
      await registration.ensure(reason);
    }
    expect(sent, hasLength(1));
  });

  test('401 is not remembered: the next trigger reports again', () async {
    failures.add(_status(401));
    await start();
    expect(sent, hasLength(1));
    expect(settings.getString(SettingKeys.liveUpdateReportedHash), isNull);

    await registration.ensure('device registered');
    expect(sent, hasLength(2));
    await registration.ensure('resume');
    expect(sent, hasLength(2));
  });

  test('400 is remembered for six hours, and not re-sent before', () async {
    failures.add(_status(400));
    await start();
    await registration.ensure('resume');
    await registration.ensure('device registered');
    expect(sent, hasLength(1));

    // Something changed: sent again at once.
    capable = false;
    await registration.ensure('resume');
    expect(sent, hasLength(2));

    // And an unchanged refusal is asked again after six hours.
    failures.add(_status(400));
    capable = true;
    await registration.ensure('resume');
    expect(sent, hasLength(3));
    now = now.add(const Duration(hours: 6));
    await registration.ensure('resume');
    expect(sent, hasLength(4));
  });

  for (final failure in <String, Object Function()>{
    '500': () => _status(500),
    '503': () => _status(503),
    '408': () => _status(408),
    '429': () => _status(429),
    'no answer': () => _noAnswer,
  }.entries) {
    test('${failure.key} is retried once, five minutes later', () {
      fakeAsync((async) {
        failures.addAll([failure.value(), failure.value()]);
        registration.start();
        async.flushMicrotasks();
        expect(sent, hasLength(1));
        expect(settings.getString(SettingKeys.liveUpdateReportedHash), isNull);

        async.elapse(const Duration(minutes: 4, seconds: 59));
        expect(sent, hasLength(1));
        async.elapse(const Duration(seconds: 1));
        expect(sent, hasLength(2));

        // The retry failed too: no more timers, pending for the next trigger.
        async.elapse(const Duration(hours: 2));
        expect(sent, hasLength(2));
        registration.ensure('resume');
        async.flushMicrotasks();
        expect(sent, hasLength(3));
        expect(
          settings.getString(SettingKeys.liveUpdateReportedHash),
          isNotNull,
        );
      });
    });
  }

  test('a retry that succeeds clears it', () {
    fakeAsync((async) {
      failures.add(_status(503));
      registration.start();
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 5));
      expect(sent, hasLength(2));
      expect(settings.getString(SettingKeys.liveUpdateReportedHash), isNotNull);

      async.elapse(const Duration(hours: 1));
      registration.ensure('resume');
      async.flushMicrotasks();
      expect(sent, hasLength(2));
    });
  });

  test('a trigger before the retry supersedes it', () {
    fakeAsync((async) {
      failures.add(_status(503));
      registration.start();
      async.flushMicrotasks();
      registration.ensure('resume');
      async.flushMicrotasks();
      expect(sent, hasLength(2));

      // The resume answered; the retry it replaced never fires.
      async.elapse(const Duration(minutes: 10));
      expect(sent, hasLength(2));
    });
  });

  test('a change mid-report is reported right after it', () async {
    final gate = Completer<void>();
    final calls = <bool>[];
    final slow = create(
      report: (t, e) async {
        calls.add(e);
        if (calls.length == 1) await gate.future;
      },
    )..start();
    await pumpEventQueue();
    capable = false;
    unawaited(slow.ensure('resume'));
    await pumpEventQueue();
    expect(calls, [true]);

    gate.complete();
    await pumpEventQueue();
    expect(calls, [true, false]);
    slow.dispose();
  });
}
