import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/platform/home_widget/widget_snapshot_writer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/widget_snapshot');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'writes a typed kind and encoded JSON without exposing a file path',
    () async {
      final writer = IosWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );
      const json = '{"schemaVersion":1}';

      final result = await writer.write(
        kind: WidgetSnapshotKind.weatherForecast,
        json: json,
      );

      expect(result.isOk, isTrue);
      expect(calls.single.method, 'write');
      expect(calls.single.arguments, {'kind': 'weatherForecast', 'json': json});
    },
  );

  test('writes current weather with a source identifier without exposing a file path', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: true,
    );

    const json = '{"schemaVersion":5}';

    final result = await writer.write(
      kind: WidgetSnapshotKind.currentWeather,
      json: json,
      sourceIdentifier: 'region:220',
    );

    expect(result.isOk, isTrue);
    expect(calls.single.method, 'write');
    expect(calls.single.arguments, {
      'kind': 'currentWeather',
      'json': json,
      'sourceIdentifier': 'region:220',
    });
  });

  test('unsupported platform does not call the native channel', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: false,
    );

    final result = await writer.write(
      kind: WidgetSnapshotKind.weatherForecast,
      json: '{}',
    );

    expect(
      (result.failureOrNull as WidgetSnapshotFailure).reason,
      WidgetSnapshotFailureReason.unavailable,
    );
    expect(calls, isEmpty);
  });

  test('missing plugin is a typed unavailable failure', () async {
    messenger.setMockMethodCallHandler(channel, null);
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: true,
    );

    final result = await writer.write(
      kind: WidgetSnapshotKind.weatherForecast,
      json: '{}',
    );

    expect(
      (result.failureOrNull as WidgetSnapshotFailure).reason,
      WidgetSnapshotFailureReason.unavailable,
    );
  });

  test('unexpected write error maps to writeFailed', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: _ThrowingMethodChannel(StateError('unexpected')),
      isSupportedPlatform: true,
    );

    final result = await writer.write(
      kind: WidgetSnapshotKind.weatherForecast,
      json: '{}',
    );

    final failure = result.failureOrNull as WidgetSnapshotFailure;
    expect(failure.reason, WidgetSnapshotFailureReason.writeFailed);
    expect(failure.message, 'Widget snapshot could not be written.');
  });

  test('clears a typed kind without exposing a file path', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: true,
    );

    final result = await writer.clear(kind: WidgetSnapshotKind.currentWeather);

    expect(result.isOk, isTrue);
    expect(calls.single.method, 'clear');
    expect(calls.single.arguments, {'kind': 'currentWeather'});
  });

  test('clear on an unsupported platform does not call the channel', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: false,
    );

    final result = await writer.clear(kind: WidgetSnapshotKind.currentWeather);

    expect(
      (result.failureOrNull as WidgetSnapshotFailure).reason,
      WidgetSnapshotFailureReason.unavailable,
    );
    expect(calls, isEmpty);
  });

  test('clear maps a missing plugin to unavailable', () async {
    messenger.setMockMethodCallHandler(channel, null);
    final writer = IosWidgetSnapshotWriter(
      channel: channel,
      isSupportedPlatform: true,
    );

    final result = await writer.clear(kind: WidgetSnapshotKind.currentWeather);

    expect(
      (result.failureOrNull as WidgetSnapshotFailure).reason,
      WidgetSnapshotFailureReason.unavailable,
    );
  });

  test('unexpected clear error maps to writeFailed', () async {
    final writer = IosWidgetSnapshotWriter(
      channel: _ThrowingMethodChannel(StateError('unexpected')),
      isSupportedPlatform: true,
    );

    final result = await writer.clear(kind: WidgetSnapshotKind.currentWeather);

    final failure = result.failureOrNull as WidgetSnapshotFailure;
    expect(failure.reason, WidgetSnapshotFailureReason.writeFailed);
    expect(failure.message, 'Widget snapshot could not be cleared.');
  });

  for (final entry in <String, WidgetSnapshotFailureReason>{
    'invalid_kind': WidgetSnapshotFailureReason.invalidKind,
    'app_group_unavailable': WidgetSnapshotFailureReason.appGroupUnavailable,
    'write_failed': WidgetSnapshotFailureReason.writeFailed,
  }.entries) {
    test('clear ${entry.key} maps to a typed failure', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: entry.key),
      );
      final writer = IosWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );

      final result = await writer.clear(
        kind: WidgetSnapshotKind.currentWeather,
      );

      expect(
        (result.failureOrNull as WidgetSnapshotFailure).reason,
        entry.value,
      );
    });
  }

  for (final entry in <String, WidgetSnapshotFailureReason>{
    'invalid_kind': WidgetSnapshotFailureReason.invalidKind,
    'invalid_payload': WidgetSnapshotFailureReason.invalidPayload,
    'app_group_unavailable': WidgetSnapshotFailureReason.appGroupUnavailable,
    'write_failed': WidgetSnapshotFailureReason.writeFailed,
  }.entries) {
    test('${entry.key} maps to a typed failure', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: entry.key),
      );

      final writer = IosWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );

      final result = await writer.write(
        kind: WidgetSnapshotKind.weatherForecast,
        json: '{}',
      );

      expect(
        (result.failureOrNull as WidgetSnapshotFailure).reason,
        entry.value,
      );
    });
  }

  test(
    'writes the location catalog kind without exposing a file path',
    () async {
      final writer = IosWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );

      const json = '{"schemaVersion":1,"locations":[]}';

      final result = await writer.write(
        kind: WidgetSnapshotKind.locationCatalog,
        json: json,
      );

      expect(result.isOk, isTrue);
      expect(calls.single.method, 'write');
      expect(calls.single.arguments, {'kind': 'locationCatalog', 'json': json});
    },
  );

  test(
    'iOS renews the same acquisition and writes with the new handle',
    () async {
      final writer = IosWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'reserveCurrentWeather') {
          return 'ticket-${calls.length}';
        }
        return null;
      });
      const source = 'region:407';
      final reserve = writer.reservationForRequest<int>();
      Future<void> publish(String code, int time) async {
        await writer.write(
          kind: WidgetSnapshotKind.currentWeather,
          json: '$time',
          sourceIdentifier: source,
        );
      }

      expect(await reserve(source, publish), isNotNull);
      final handoff = await reserve(source, publish);
      await handoff!('407', 20);
      expect(calls.map((call) => call.arguments), [
        {'sourceIdentifier': source},
        {'sourceIdentifier': source, 'handoff': 'ticket-1'},
        {
          'sourceIdentifier': source,
          'kind': 'currentWeather',
          'json': '20',
          'reservation': 'ticket-2',
        },
      ]);
    },
  );

  for (final handoff in [false, true]) {
    testWidgets(
      'late iOS reservation is released after timeout (handoff=$handoff)',
      (tester) async {
        final writer = IosWidgetSnapshotWriter(
          channel: channel,
          isSupportedPlatform: true,
        );
        final released = Completer<void>();
        final late = Completer<String>();
        final reserve = writer.reservationForRequest<int>(released.future);
        Future<void> publish(String code, int value) async => fail('timed out');
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'reserveCurrentWeather') {
            if (handoff && calls.length == 1) return 'first';
            return late.future;
          }
          return null;
        });
        const source = 'current-location';
        if (handoff) expect(await reserve(source, publish), isNotNull);
        final pending = reserve(source, publish);
        await tester.pump(const Duration(seconds: 1));
        expect(await pending, isNull);
        released.complete();
        await tester.pump();
        late.complete('late');
        await tester.pump();
        expect(await reserve(source, publish), isNull);
        expect(
          calls.where((c) => c.method == 'reserveCurrentWeather'),
          hasLength(handoff ? 2 : 1),
        );
        expect(calls.last.method, 'releaseCurrentWeather');
        expect(calls.last.arguments, {'reservation': 'late'});
      },
    );
  }

  group('AndroidWidgetSnapshotWriter', () {
    test(
      'reservations follow asynchronous publications in reverse order',
      () async {
        final writer = AndroidWidgetSnapshotWriter(
          channel: channel,
          isSupportedPlatform: true,
        );
        var number = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'reserveCurrentWeather') {
            return [++number, number + 3];
          }
          calls.add(call);
          return null;
        });
        Future<void> publish(String source, int value) async {
          await Future<void>.value();
          await writer.write(
            kind: WidgetSnapshotKind.currentWeather,
            json: '{}',
            sourceIdentifier: source,
          );
        }

        final first = await writer.reserveCurrentWeather(
          'current-location',
          publish,
        );
        final second = await writer.reserveCurrentWeather(
          'region:407',
          publish,
        );
        await second!('region:407', 1);
        await first!('current-location', 2);
        await first('region:407', 3);
        expect(calls.map((call) => (call.arguments as Map)['generation']), [
          [2, 5],
          [1, 4],
        ]);
      },
    );

    test(
      'handoff renews admission without overtaking a native worker',
      () async {
        final writer = AndroidWidgetSnapshotWriter(
          channel: channel,
          isSupportedPlatform: true,
        );
        var issued = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'reserveCurrentWeather') {
            return [++issued, issued + 7];
          }
          calls.add(call);
          return null;
        });
        const source = 'current-location';
        Future<void> publish(String code, int time) async {
          await writer.write(
            kind: WidgetSnapshotKind.currentWeather,
            json: '$time',
            sourceIdentifier: source,
          );
        }

        final reserve = writer.reservationForRequest<int>();
        expect(await reserve(source, publish), isNotNull);
        issued++; // A worker acquired a newer location while HTTP was pending.
        final handoff = await reserve(source, publish);
        expect(issued, 3);
        await handoff!('407', 20);
        expect((calls.single.arguments as Map)['generation'], [1, 8]);
      },
    );

    test('handoff cannot invent a missing order or change source', () async {
      final writer = AndroidWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );
      var issued = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (++issued == 1) return null;
        return [issued, issued];
      });
      Future<void> publish(String code, int time) async {}
      final failed = writer.reservationForRequest<int>();
      expect(await failed('current-location', publish), isNull);
      expect(await failed('current-location', publish), isNull);
      final next = writer.reservationForRequest<int>();
      expect(await next('current-location', publish), isNotNull);
      expect(await next('region:407', publish), isNull);
      expect(issued, 2);
    });

    test('speaks the same protocol as the iOS writer', () async {
      final writer = AndroidWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: true,
      );

      const json = '{"schemaVersion":7}';

      final result = await writer.write(
        kind: WidgetSnapshotKind.currentWeather,
        json: json,
        sourceIdentifier: 'current-location',
      );

      expect(result.isOk, isTrue);
      // One protocol, two platforms: the same method, the same keys.
      expect(calls.single.method, 'write');
      expect(calls.single.arguments, {
        'kind': 'currentWeather',
        'json': json,
        'sourceIdentifier': 'current-location',
      });
    });

    test('maps the platform error codes the same way', () async {
      final writer = AndroidWidgetSnapshotWriter(
        channel: _ThrowingMethodChannel(
          PlatformException(code: 'invalid_payload'),
        ),
        isSupportedPlatform: true,
      );

      final result = await writer.write(
        kind: WidgetSnapshotKind.currentWeather,
        json: '{}',
      );

      expect(
        (result.failureOrNull as WidgetSnapshotFailure).reason,
        WidgetSnapshotFailureReason.invalidPayload,
      );
    });

    for (final method in ['write', 'clear']) {
      test('$method maps write_failed to writeFailed', () async {
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: 'write_failed'),
        );
        final writer = AndroidWidgetSnapshotWriter(
          channel: channel,
          isSupportedPlatform: true,
        );

        final result = method == 'write'
            ? await writer.write(
                kind: WidgetSnapshotKind.currentWeather,
                json: '{}',
              )
            : await writer.clear(kind: WidgetSnapshotKind.currentWeather);

        expect(
          (result.failureOrNull as WidgetSnapshotFailure).reason,
          WidgetSnapshotFailureReason.writeFailed,
        );
      });
    }

    test('does not call a channel on a platform it is not on', () async {
      final writer = AndroidWidgetSnapshotWriter(
        channel: channel,
        isSupportedPlatform: false,
      );

      final result = await writer.clear(
        kind: WidgetSnapshotKind.currentWeather,
      );

      expect(result.failureOrNull, isA<WidgetSnapshotFailure>());
      expect(calls, isEmpty);
    });
  });

  group('createWidgetSnapshotWriter', () {
    test('answers a writer on every platform, never null', () {
      // The wiring sites call this unconditionally: bootstrap for the location
      // catalog and the weather providers for the current weather. On the test
      // host — neither iOS nor Android — it must still answer a writer, whose
      // calls fail the way an absent extension does rather than throwing.
      expect(createWidgetSnapshotWriter(), isA<WidgetSnapshotWriter>());
    });

    test('selects the Android writer for Android', () {
      expect(
        createWidgetSnapshotWriter(isIOS: false, isAndroid: true),
        isA<AndroidWidgetSnapshotWriter>(),
      );
    });

    test('selects the iOS writer for iOS', () {
      expect(
        createWidgetSnapshotWriter(isIOS: true, isAndroid: false),
        isA<IosWidgetSnapshotWriter>(),
      );
    });

    test('prefers iOS when a build somehow reports both', () {
      // `dart:io` cannot report both, but the branch order is a decision worth
      // pinning: the iOS writer is the one whose storage is the App Group.
      expect(
        createWidgetSnapshotWriter(isIOS: true, isAndroid: true),
        isA<IosWidgetSnapshotWriter>(),
      );
    });

    test('answers the unsupported writer anywhere else', () {
      expect(
        createWidgetSnapshotWriter(isIOS: false, isAndroid: false),
        isA<UnsupportedWidgetSnapshotWriter>(),
      );
    });

    test(
      'the unsupported writer reports unavailable rather than throwing',
      () async {
        const writer = UnsupportedWidgetSnapshotWriter();

        final result = await writer.write(
          kind: WidgetSnapshotKind.locationCatalog,
          json: '{}',
        );

        expect(
          (result.failureOrNull as WidgetSnapshotFailure).reason,
          WidgetSnapshotFailureReason.unavailable,
        );
      },
    );
  });
}

final class _ThrowingMethodChannel extends MethodChannel {
  const _ThrowingMethodChannel(this.error) : super('test/throwing');

  final Object error;

  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) =>
      Future<T?>.error(error);
}
