/// The FCM entry point: only `lu` is recognised, a push without it is left
/// exactly to the path it always took, and a push with it is never drawn as
/// an ordinary notification — by this version or an older one.
library;

import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/core/notifications/live_update/live_update_push.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payload_vectors.dart';

final _origin = DateTime.utc(2026, 11, 28, 17, 48, 25);
final _now = _origin.add(const Duration(seconds: 2));
final _zh = lookupAppLocalizations(const Locale('zh', 'TW'));

/// The shared vector [name] as a push, originating at [origin].
Map<String, dynamic> _push(String name, {DateTime? origin}) => {
  'lu': vectorLu(name, origin: origin ?? _origin, eventId: '1150000123'),
};

/// Answers [level] (3級 by default) and an arrival 20 s after origin, and
/// counts the asks; with [unknown], no position to estimate from.
final class _FakeEstimator implements LiveUpdateLocalEstimator {
  _FakeEstimator({this.fails = false, this.level = 3, this.unknown = false});

  final bool fails;
  final int level;
  final bool unknown;
  final List<LiveUpdatePush> asked = [];

  @override
  Future<LiveUpdateLocalEstimate?> estimate(LiveUpdatePush push) async {
    asked.add(push);
    if (fails) throw StateError('no table');
    if (unknown) return null;
    return (
      level: level,
      arrival: push.report.originTime.add(const Duration(seconds: 20)),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(LiveUpdateNotifier.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return 'posted';
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<LiveUpdateOutcome?> handle(
    Map<String, dynamic> data, {
    LiveUpdateLocalEstimator? estimator,
  }) => handleLiveUpdatePush(
    data,
    estimator: estimator ?? _FakeEstimator(),
    notifier: LiveUpdateNotifier(isAndroid: true),
    l10n: _zh,
    now: _now,
    clockOffset: Duration.zero,
  );

  test('a push without lu is not one, and touches nothing', () async {
    final estimator = _FakeEstimator();
    final outcome = await handle({
      'channel': 'eew_alert-important-v2',
      'title': '緊急地震速報',
      'body': '花蓮縣近海',
    }, estimator: estimator);

    expect(outcome, isNull);
    expect(calls, isEmpty);
    expect(estimator.asked, isEmpty);
  });

  test('the retired liveUpdate key is not one either', () async {
    expect(await handle({'liveUpdate': '{}'}), isNull);
  });

  test('a Live Update push is estimated, then drawn natively', () async {
    final estimator = _FakeEstimator();
    final outcome = await handle(
      _push('trem-local-nsspe'),
      estimator: estimator,
    );

    expect(outcome, LiveUpdateOutcome.posted);
    expect(estimator.asked.single.eventId, '1150000123');
    final args = calls.single.arguments as Map<Object?, Object?>;
    expect(calls.single.method, 'post');
    expect(args['key'], 'trem:1150000123');
    expect(args['title'], '緊急地震速報 #3');
    expect(
      args['countdownUntil'],
      _origin.add(const Duration(seconds: 20)).millisecondsSinceEpoch,
    );
  });

  test('a report with nothing to estimate does not ask', () async {
    for (final name in ['trem-cancel', 'trem-no-source-parameters']) {
      final estimator = _FakeEstimator();
      await handle(_push(name), estimator: estimator);
      expect(estimator.asked, isEmpty, reason: name);
    }
  });

  test('a push that arrives is drawn, however weak the shaking here', () async {
    // The backend starts one for every township on every warning; nothing on
    // this side holds one back for a low local intensity.
    for (final estimator in [
      _FakeEstimator(level: 0),
      _FakeEstimator(level: 1),
      _FakeEstimator(unknown: true),
    ]) {
      calls.clear();
      expect(
        await handle(_push('trem-low-undetermined'), estimator: estimator),
        LiveUpdateOutcome.posted,
      );
      expect(calls.single.method, 'post');
    }
    // A report whose maximum estimate is 0 — not felt anywhere — too.
    calls.clear();
    expect(
      await handle(
        _push('trem-max-estimate-zero'),
        estimator: _FakeEstimator(level: 0),
      ),
      LiveUpdateOutcome.posted,
    );
    expect(calls.single.method, 'post');
  });

  test('a failed estimate costs only the estimate', () async {
    final outcome = await handle(
      _push('cwa-alert'),
      estimator: _FakeEstimator(fails: true),
    );

    expect(outcome, LiveUpdateOutcome.posted);
    final args = calls.single.arguments as Map<Object?, Object?>;
    expect(args['chipText'], '未提供');
  });

  test('an unreadable one is handled, and nothing is drawn', () async {
    for (final lu in [
      '',
      't|1|u',
      // The format before ts: its fourth field is the version.
      't|1|u|1|3|0|1795888105',
      't|1|u|1795888115|2|3|0|1795888105',
    ]) {
      expect(
        await handle({'lu': lu}),
        LiveUpdateOutcome.unreadable,
        reason: lu,
      );
    }
    expect(calls, isEmpty);
  });

  test('one for an earthquake too old to be going is not drawn', () async {
    final outcome = await handle(
      _push(
        'trem-usable',
        origin: _now.subtract(liveUpdateMaxAge + const Duration(seconds: 1)),
      ),
    );

    expect(outcome, LiveUpdateOutcome.expired);
    expect(calls, isEmpty);
  });

  test('no cutoff 250 s after origin: the card lasts until its end', () async {
    // The server keeps an event's card current — keepalives every 60 s — and
    // ends it 250 s after the last report, so a push minutes after origin is
    // ordinary.
    for (final age in [
      const Duration(seconds: 251),
      const Duration(minutes: 8),
      liveUpdateMaxAge - const Duration(seconds: 1),
    ]) {
      calls.clear();
      expect(
        await handle(_push('trem-usable', origin: _now.subtract(age))),
        LiveUpdateOutcome.posted,
        reason: '$age',
      );
      expect(calls.single.method, 'post');
    }
  });

  test('a native failure is reported, never thrown', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'boom');
    });

    expect(await handle(_push('cwa-alert')), LiveUpdateOutcome.failed);
  });

  test('an older app version finds no ordinary notification in it', () {
    final push = _push('trem-severe');

    expect(contentFromData(push), isNull);
    // The terminated path hands the payload to awesome as it is; with no
    // `content` it is passed through untouched and awesome refuses it.
    expect(jsonDataWithNotificationId(push), same(push));
  });

  test('the language follows the device, resolved as the app resolves it', () {
    String kind(List<Locale> locales) =>
        liveUpdateLocalizations(locales).liveUpdateKindWarning;

    expect(
      kind(const [
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      ]),
      '緊急地震速報',
    );
    expect(kind(const [Locale('zh', 'CN')]), '紧急地震预警');
    expect(kind(const [Locale('en', 'US')]), 'Emergency earthquake alert');
    expect(kind(const [Locale('ja', 'JP')]), '緊急地震速報');
    // A language the app does not speak falls back to its home locale.
    expect(kind(const [Locale('de', 'DE')]), '緊急地震速報');
  });
}
