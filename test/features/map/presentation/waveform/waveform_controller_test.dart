/// Waveform controller: when it is connected, what it asks for, and when the
/// trace may be called live.
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_controller.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

import 'fake_waveforms.dart';

void main() {
  group('station', () {
    test('starts with the first', () {
      _run((world) {
        world.open();
        expect(world.controller.station?.code, 'KHH1');
        // Only a choice is remembered: the last one may just be down today.
        expect(world.settings.getString(SettingKeys.waveformStation), isNull);
      });
    });

    test('starts with the one chosen last time while it is listed', () {
      _run((world) {
        world.settings.setString(SettingKeys.waveformStation, 'ET.TNN1');
        world.open();
        expect(world.controller.station?.code, 'TNN1');
      });
      _run((world) {
        world.settings.setString(SettingKeys.waveformStation, 'ET.GONE');
        world.open();
        expect(world.controller.station?.code, 'KHH1');
        expect(
          world.settings.getString(SettingKeys.waveformStation),
          'ET.GONE',
        );
      });
    });

    test('a choice is remembered', () {
      _run((world) {
        world.open();
        world.controller.showStation(world.waveforms.list.last);
        expect(world.controller.station?.code, 'TNN1');
        expect(
          world.settings.getString(SettingKeys.waveformStation),
          'ET.TNN1',
        );
      });
    });

    test('a failed list is passed on and connects to nothing', () {
      _run((world) {
        world.waveforms.answer = const Err(NetworkFailure('down'));
        world.controller.start();
        world.controller.loadStations();
        expect(world.controller.stations, isNull);
        world.async.elapse(const Duration(seconds: 5));
        expect(world.controller.stations?.isOk, isFalse);
        expect(world.controller.station, isNull);
        expect(world.waveforms.opened, 0);

        world.waveforms.answer = null;
        world.controller.loadStations();
        expect(world.controller.stations, isNull, reason: 'loading again');
        world.async.flushMicrotasks();
        expect(world.controller.stations?.valueOrNull, world.waveforms.list);
        expect(world.controller.station?.code, 'KHH1');
      });
    });

    test('a list that fails or empties later leaves the one shown', () {
      _run((world) {
        world.open();
        for (final answer in const [
          Err<List<WaveformStation>>(NetworkFailure('down')),
          Ok<List<WaveformStation>>([]),
        ]) {
          world.waveforms.answer = answer;
          world.controller.loadStations();
          world.settle();
          expect(world.controller.stations?.valueOrNull, world.waveforms.list);
          expect(world.controller.station?.code, 'KHH1');
          expect(world.waveforms.opened, 1);
        }
      });
    });

    test('is named by its city, with its code where two share one, and '
        'outside Taiwan by its place', () {
      _run((world) {
        world.waveforms.list.addAll([
          FakeWaveforms.station('TNN2', '臺南市'),
          FakeWaveforms.station('YOJ', null, network: 'JP'),
          FakeWaveforms.station('NEW', null, network: 'JP'),
        ]);
        world.open();
        final l10n = lookupAppLocalizations(const Locale('en'));
        expect(
          world.waveforms.list.map((s) => world.controller.nameOf(l10n, s)),
          ['高雄市', '臺南市 TNN1', '臺南市 TNN2', 'Yonaguni', 'NEW'],
        );
      });
    });
  });

  group('connection', () {
    test('exists only between start and stop', () {
      _run((world) {
        world.controller.loadStations();
        world.async.elapse(const Duration(seconds: 1));
        expect(world.waveforms.opened, 0, reason: 'not on screen yet');

        world.controller.start();
        world.controller.start();
        world.settle(Duration.zero);
        expect(world.waveforms.opened, 1, reason: 'the first does not wait');
        expect(world.waveforms.open, 1);

        world.controller.stop();
        world.async.flushMicrotasks();
        expect(world.waveforms.open, 0);
        world.async.elapse(const Duration(minutes: 1));
        expect(world.waveforms.opened, 1);
      });
    });

    test('is one for all the stations', () {
      _run((world) {
        world.open();
        expect(world.waveforms.followed, world.waveforms.list);
      });
    });

    test('a choice shows at once, from what is already here', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.send(seconds: 5);
        world.send(seconds: 3, station: world.waveforms.list.last);

        var ticks = 0;
        world.controller.ticks.addListener(() => ticks++);
        for (var i = 1; i <= 50; i++) {
          final station = world.waveforms.list[i % 2];
          world.controller.showStation(station);
          expect(world.controller.station, station);
          expect(world.controller.trace.endIndex, i.isOdd ? 150 : 250);
          expect(
            world.controller.spectrogram.trace,
            same(world.controller.trace),
          );
          expect(world.controller.status, RealtimeStatus.live);
          expect(ticks, i, reason: 'the plots change at once');
        }
        world.settle();
        expect(world.waveforms.opened, 1);
      });
    });

    test('is replaced when a station comes or goes, keeping the others', () {
      _run((world) {
        final [first, last] = world.waveforms.list;
        world.open();
        world.waveforms.connect();
        world.send(seconds: 5);
        final trace = world.controller.trace;
        final newest = trace.newest;

        final added = FakeWaveforms.station('NAN1', '南投縣');
        world.waveforms.answer = Ok([first, added]);
        world.controller.loadStations();
        world.settle();
        expect(world.waveforms.opened, 2);
        expect(world.waveforms.followed, [first, added]);
        expect(world.controller.trace, same(trace));
        expect(world.waveforms.since(first), newest);
        expect(world.waveforms.since(added), world.ago(_window));
        expect(world.controller.excessOf(last), isNull);
      });
    });

    test('flicking between tabs opens one connection, not one each', () {
      _run((world) {
        world.open();
        for (var i = 0; i < 10; i++) {
          world.controller.stop();
          world.async.elapse(const Duration(milliseconds: 100));
          world.controller.start();
          world.async.elapse(const Duration(milliseconds: 100));
        }
        world.settle();
        expect(world.waveforms.opened, 2);
        expect(world.waveforms.open, 1);
      });
    });

    test('never opens more than twelve a minute, and never waits for one over '
        'ten seconds', () {
      _run((world) {
        world.open();
        final opened = <Duration>[world.async.elapsed];
        while (opened.length < 60) {
          final back = world.async.elapsed;
          world.controller
            ..stop()
            ..start();
          final before = world.waveforms.opened;
          while (world.waveforms.opened == before) {
            world.async.elapse(const Duration(milliseconds: 100));
          }
          opened.add(world.async.elapsed);
          expect(opened.last - back, lessThanOrEqualTo(_tenSeconds));
        }
        for (final from in opened) {
          final within = opened.where(
            (at) => at >= from && at - from < const Duration(minutes: 1),
          );
          expect(within.length, lessThanOrEqualTo(12));
        }

        // A rest makes the next one quick again.
        world.async.elapse(const Duration(minutes: 1));
        world.controller.stop();
        world.controller.start();
        world.settle();
        expect(world.waveforms.opened, 61);
      });
    });

    test('the client\'s own retries count as connections', () {
      _run((world) {
        world.open();
        for (var i = 0; i < 5; i++) {
          world.waveforms.disconnect();
          world.waveforms.connecting();
        }
        world.controller
          ..stop()
          ..start();
        world.async.elapse(const Duration(seconds: 9));
        expect(world.waveforms.opened, 1);
        world.async.elapse(const Duration(seconds: 1));
        expect(world.waveforms.opened, 2);
      });
    });

    test('is never doubled: the old one is closed before the next opens', () {
      _run((world) {
        world.open();
        world.waveforms.closing = Completer<void>();
        for (var i = 0; i < 2; i++) {
          world.controller
            ..stop()
            ..start();
          world.settle();
        }
        expect(world.waveforms.opened, 1, reason: 'the first is still closing');

        world.waveforms.closing!.complete();
        world.async.flushMicrotasks();
        expect(world.waveforms.opened, 2);
        expect(world.waveforms.open, 1);
      });
    });

    test('dispose closes it, and a late station list opens nothing', () {
      _run((world) {
        world.controller.start();
        world.controller.loadStations();
        world.controller.dispose();
        world.settle();
        expect(world.waveforms.opened, 0);
      }, disposed: true);
      _run((world) {
        world.open();
        world.controller.dispose();
        world.async.flushMicrotasks();
        expect(world.waveforms.open, 0);
      }, disposed: true);
    });

    test('asks for the whole window first, then only for what was missed', () {
      _run((world) {
        final [first, last] = world.waveforms.list;
        List<DateTime> since() => [
          world.waveforms.since(first),
          world.waveforms.since(last),
        ];
        world.open();
        expect(since(), List.filled(2, world.ago(_window)));

        world.waveforms.connect();
        world.send(seconds: 30);
        final newest = world.controller.trace.newest!;
        world.controller.stop();
        world.async.elapse(const Duration(minutes: 2));
        expect(world.controller.trace.newest, newest, reason: 'stop keeps it');

        // Each from its own end: the other has sent nothing.
        world.controller.start();
        world.settle();
        expect(since(), [newest, world.ago(_window)]);

        // Longer away than the window is wide: nothing held is of use.
        world.controller.stop();
        world.async.elapse(const Duration(minutes: 6));
        world.controller.start();
        world.settle();
        expect(since(), List.filled(2, world.ago(_window)));
      });
    });

    test('a sample stamped in the future is not what it resumes from', () {
      _run((world) {
        world.open();
        world.waveforms.samples(world.ago(const Duration(hours: -1)), 1);
        expect(
          world.waveforms.since(world.controller.station!),
          world.ago(_window),
        );
      });
    });

    test('tapping what is already shown changes nothing', () {
      _run((world) {
        world.open();
        world.controller.showStation(world.controller.station!);
        world.controller.loadStations();
        world.settle();
        expect(world.waveforms.opened, 1);
      });
    });
  });

  group('status', () {
    test('is live only while the newest sample is under ten seconds old', () {
      _run((world) {
        world.open();
        expect(world.controller.status, RealtimeStatus.connecting);
        world.waveforms.connect();
        expect(world.controller.status, isNot(RealtimeStatus.live));

        world.send(seconds: 2);
        expect(world.controller.status, RealtimeStatus.live);
        world.async.elapse(const Duration(seconds: 9));
        expect(world.controller.status, RealtimeStatus.live);

        // Still connected, nothing more arrives.
        world.async.elapse(const Duration(seconds: 2));
        expect(world.controller.status, RealtimeStatus.stale);
        world.send(seconds: 1);
        expect(world.controller.status, RealtimeStatus.live);
      });
    });

    test('a station that is late by nature is live by its own measure', () {
      _run((world) {
        world.waveforms.answer = Ok([
          FakeWaveforms.station(
            'YULB',
            '花蓮縣',
            network: 'TW',
            liveLimit: const Duration(minutes: 2),
          ),
        ]);
        world.open();
        world.waveforms.connect();
        world.waveforms.samples(world.ago(const Duration(seconds: 80)), 20);
        expect(world.controller.status, RealtimeStatus.live);
        world.async.elapse(const Duration(seconds: 59));
        expect(world.controller.status, RealtimeStatus.live);
        world.async.elapse(const Duration(seconds: 2));
        expect(world.controller.status, RealtimeStatus.stale);
      });
    });

    test('a station that sends nothing goes stale with an empty trace', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.async.elapse(const Duration(seconds: 9));
        expect(world.controller.status, RealtimeStatus.connecting);
        world.async.elapse(const Duration(seconds: 2));
        expect(world.controller.status, RealtimeStatus.stale);
        expect(world.controller.trace.isEmpty, isTrue);
      });
    });

    test('replaying what was missed is connecting, not stale and not live', () {
      _run((world) {
        world.open();
        final seen = world.watchStatus();
        world.waveforms.connect();
        for (var age = 300; age > 0; age -= 10) {
          world.waveforms.samples(world.ago(Duration(seconds: age)), 10);
        }
        expect(seen, [RealtimeStatus.live]);
      });
    });

    test('is each station\'s own', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.send(seconds: 2);
        world.async.elapse(const Duration(seconds: 5));
        world.controller.showStation(world.waveforms.list.last);
        expect(world.controller.status, RealtimeStatus.connecting);
        world.async.elapse(const Duration(seconds: 6));
        expect(world.controller.status, RealtimeStatus.stale);
        world.send(seconds: 2, station: world.waveforms.list.last);
        expect(world.controller.status, RealtimeStatus.live);
        world.controller.showStation(world.waveforms.list.first);
        expect(world.controller.status, RealtimeStatus.stale);
      });
    });

    test('dropped before anything came is offline', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.waveforms.disconnect();
        expect(world.controller.status, RealtimeStatus.offline);
      });
    });

    test('samples from the future are not live', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.waveforms.samples(world.ago(const Duration(minutes: -3)), 1);
        world.async.elapse(const Duration(seconds: 11));
        expect(world.controller.status, RealtimeStatus.stale);
      });
    });

    test('a lost connection is offline at once and until one is up again', () {
      _run((world) {
        world.open();
        world.waveforms.connect();
        world.send(seconds: 2);
        final seen = world.watchStatus();
        world.waveforms.disconnect();
        expect(world.controller.status, RealtimeStatus.offline);

        // The retries themselves are not worth a flicker.
        world.waveforms.connecting();
        world.async.elapse(const Duration(seconds: 3));
        world.waveforms.disconnect();
        expect(seen, [RealtimeStatus.offline]);

        world.waveforms.connecting();
        world.waveforms.connect();
        world.send(seconds: 2);
        expect(seen, [RealtimeStatus.offline, RealtimeStatus.live]);
      });
    });
  });

  group('how much a station stands out', () {
    test('is told for every station, shown or not', () {
      _run((world) {
        final [first, last] = world.waveforms.list;
        world.open();
        world.waveforms.connect();
        world.send(seconds: 120, amplitude: 1);
        world.send(seconds: 120, amplitude: 100, station: last);
        world.async.elapse(const Duration(seconds: 1));
        expect(world.controller.excessOf(first), closeTo(0, 1));
        expect(world.controller.excessOf(last), closeTo(0, 1));

        world.async.elapse(const Duration(seconds: 3));
        world.send(seconds: 4, amplitude: 1);
        world.send(seconds: 4, amplitude: 10000, station: last);
        world.async.elapse(const Duration(seconds: 1));
        expect(world.controller.excessOf(first), closeTo(0, 1));
        expect(world.controller.excessOf(last), closeTo(40, 1));
      });
    });

    test('is unknown as soon as the data is not current', () {
      _run((world) {
        final [first, last] = world.waveforms.list;
        double? excess() => world.controller.excessOf(first);
        world.open();
        expect(excess(), isNull);
        world.waveforms.connect();
        world.send(seconds: 60, amplitude: 1);
        world.async.elapse(const Duration(seconds: 1));
        expect(excess(), isNotNull);
        expect(world.controller.excessOf(last), isNull);

        world.async.elapse(const Duration(seconds: 10));
        expect(excess(), isNull, reason: 'nothing more came');
        world.send(seconds: 11, amplitude: 1);
        expect(excess(), isNotNull);

        world.waveforms.disconnect();
        expect(excess(), isNull, reason: 'the connection is lost');
        world.waveforms.connecting();
        world.waveforms.connect();
        expect(excess(), isNotNull);

        world.controller.stop();
        expect(excess(), isNull);
      });
    });
  });

  test('the trace is filtered to the band', () {
    _run((world) {
      world.open();
      world.waveforms.connect();
      world.waveforms.values(
        world.ago(const Duration(seconds: 20)),
        List.filled(1000, 5e5),
      );
      final trace = world.controller.trace;
      expect(trace.endIndex, 1000);
      for (var i = 0; i < 1000; i++) {
        expect(trace[i], closeTo(0, 1e-6));
      }
    });
  });

  test('ticks once a second while running; records notify nobody', () {
    _run((world) {
      world.open();
      world.waveforms.connect();
      world.send(seconds: 1);

      var ticks = 0;
      var notified = 0;
      world.controller
        ..addListener(() => notified++)
        ..ticks.addListener(() {
          ticks++;
          expect(world.controller.tickedAt(), world.now);
        });
      for (var i = 0; i < 25; i++) {
        world.async.elapse(const Duration(milliseconds: 400));
        world.waveforms.samples(
          world.ago(const Duration(milliseconds: 400)),
          .4,
        );
      }
      expect(ticks, 10);
      expect(notified, 0);

      // Between two ticks the plots do not move, whenever they paint.
      final tickedAt = world.controller.tickedAt();
      world.async.elapse(const Duration(milliseconds: 900));
      expect(world.controller.tickedAt(), tickedAt);

      world.controller.stop();
      ticks = 0;
      world.async.elapse(const Duration(seconds: 5));
      expect(ticks, 0);
    });
  });
}

/// One controller over a fake network, in fake time.
final class _World {
  _World(this.async) {
    installTime(() => now);
    controller = WaveformController(
      waveforms,
      settings,
      elapsed: FakeElapsed(() => async.elapsed),
    );
  }

  final FakeAsync async;
  final settings = SettingsStore.inMemory();
  final waveforms = FakeWaveforms();
  late final WaveformController controller;

  DateTime get now => DateTime.utc(2026, 12, 25, 12).add(async.elapsed);
  DateTime ago(Duration age) => now.subtract(age);

  /// The page on screen with its stations loaded and the first connection
  /// asked for.
  void open() {
    controller.start();
    controller.loadStations();
    settle(Duration.zero);
  }

  /// Lets the layer be back long enough to be connected again.
  void settle([Duration time = const Duration(milliseconds: 400)]) =>
      async.elapse(time);

  /// The last [seconds], delivered now.
  void send({
    required int seconds,
    double amplitude = 0,
    WaveformStation? station,
  }) => waveforms.samples(
    ago(Duration(seconds: seconds)),
    seconds.toDouble(),
    amplitude: amplitude,
    station: station,
  );

  /// Every change of status listeners are told of from now on.
  List<RealtimeStatus> watchStatus() {
    final seen = <RealtimeStatus>[];
    var last = controller.status;
    controller.addListener(() {
      if (controller.status != last) seen.add(last = controller.status);
    });
    return seen;
  }
}

const _tenSeconds = Duration(seconds: 10);

/// What is shown, and what the spectrogram needs before that.
const _window = Duration(minutes: 5, seconds: 10);

void _run(void Function(_World world) body, {bool disposed = false}) =>
    fakeAsync((async) {
      final world = _World(async);
      body(world);
      if (!disposed) world.controller.dispose();
      async.flushMicrotasks();
      expect(world.waveforms.open, 0);
      expect(async.pendingTimers, isEmpty);
    });
