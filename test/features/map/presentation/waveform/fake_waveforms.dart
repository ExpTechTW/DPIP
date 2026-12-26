/// A [WaveformRepository] with two stations and a connection the test drives,
/// and an `AppTime` that follows the test's clock.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/clock.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/server_clock.dart';
import 'package:dpip/core/realtime/server_time_source.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:seedlink/seedlink.dart' show StreamId;

/// Makes `AppTime.utc` answer [now].
void installTime(DateTime Function() now) => AppTime.install(
  ServerClock(_Clock(now), FakeElapsed(() => Duration.zero), const _NoTime()),
);

final class _Clock implements Clock {
  const _Clock(this._now);
  final DateTime Function() _now;

  @override
  DateTime now() => _now();
}

final class FakeElapsed implements Elapsed {
  const FakeElapsed(this._read);
  final Duration Function() _read;

  @override
  Duration get elapsed => _read();
}

final class _NoTime implements ServerTimeSource {
  const _NoTime();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class FakeWaveforms implements WaveformRepository {
  final List<WaveformStation> list = [
    station('KHH1', '高雄市', latitude: 22.6, longitude: 120.3),
    station('TNN1', '臺南市', latitude: 23, longitude: 120.2),
  ];

  /// What the next [stations] answers; [list] when null.
  Result<List<WaveformStation>>? answer;

  /// Connections opened so far, and open now.
  int opened = 0;
  int open = 0;

  /// Holds up the next close until completed, as a slow socket would.
  Completer<void>? closing;

  /// The stations followed last, and their `since`.
  List<WaveformStation> followed = const [];
  late DateTime Function(WaveformStation station) since;
  late StreamController<WaveformEvent> _events;

  static WaveformStation station(
    String code,
    String? city, {
    double latitude = 23,
    double longitude = 120,
    String network = 'ET',
    Duration liveLimit = const Duration(seconds: 10),
  }) => WaveformStation(
    id: StreamId(
      network: network,
      station: code,
      location: '00',
      channel: 'SHZ',
    ),
    city: city,
    latitude: latitude,
    longitude: longitude,
    countsPerUnit: 1,
    liveLimit: liveLimit,
  );

  @override
  Future<Result<List<WaveformStation>>> stations() async => answer ?? Ok(list);

  @override
  Stream<WaveformEvent> follow(
    List<WaveformStation> stations, {
    required DateTime Function(WaveformStation station) since,
  }) {
    followed = stations;
    this.since = since;
    return (_events = StreamController<WaveformEvent>(
      sync: true,
      onListen: () {
        opened++;
        open++;
        _events.add(const WaveformConnecting());
      },
      onCancel: () async {
        await closing?.future;
        open--;
      },
    )).stream;
  }

  void connecting() => _events.add(const WaveformConnecting());
  void connect() => _events.add(const WaveformConnected());
  void disconnect() => _events.add(const WaveformDisconnected());

  /// [seconds] of 50 Hz samples from [start] on: a 5 Hz wave this high, or a
  /// flat line. Of the first station unless said otherwise, like [values].
  void samples(
    DateTime start,
    double seconds, {
    double amplitude = 0,
    WaveformStation? station,
  }) => values(start, [
    for (var i = 0; i < (seconds * 50).round(); i++)
      amplitude * math.sin(2 * math.pi * i / 10),
  ], station: station);

  /// [values] at 50 Hz from [start] on.
  void values(
    DateTime start,
    List<double> values, {
    WaveformStation? station,
  }) => _events.add(
    WaveformSamples(
      station: station ?? followed.first,
      start: start,
      sampleRate: 50,
      values: Float64List.fromList(values),
    ),
  );
}
