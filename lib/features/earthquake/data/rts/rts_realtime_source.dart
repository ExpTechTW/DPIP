import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dpip/core/network/sse/sse_event.dart';
import 'package:dpip/core/realtime/sse_realtime_source.dart';
import 'package:dpip/features/earthquake/data/earthquake_api.dart';
import 'package:dpip/features/earthquake/data/rts/rts_worker.dart';
import 'package:dpip/features/earthquake/data/rts/rts_worker_service.dart';
import 'package:dpip/features/earthquake/domain/rts/rts.dart';
import 'package:dpip/features/earthquake/domain/rts/rts_live_demand.dart';

/// The live RTS feed: the `trem.rts.v1` topic of the shared Server-Sent
/// Events stream (`SseMux`).
///
/// Runs at whichever speed [RtsLiveDemand] asks for. **Live**, every frame
/// arrives (~2 Hz) and liveness is event recency — silence on a feed that
/// should be talking means trouble, and the channel ages it to stale. Asleep,
/// the server sends a frame only while a station is alerting, so silence is
/// the normal, calm answer: the source reports an empty frame (nothing
/// alerting) for as long as the connection is open and still delivering the
/// server's pings, instead of a failure. A connection that has missed them is
/// not calm but dead, and is reported and replaced as such.
///
/// A change of speed swaps the connection without a gap (see
/// [SseRealtimeSource.renew]); on the shared stream the speed belongs to the
/// connection, which runs live while this feed asks for it and is handed
/// over the same gapless way. Waking is immediate — the monitor has just
/// opened and wants the frames now — while falling asleep waits
/// [sleepDelay], so flicking between tabs does not reconnect each time.
class RtsRealtimeSource extends SseRealtimeSource<Rts> {
  /// [connect] opens one connection at the given speed — in production a
  /// lease on the shared stream (`SseMuxTopic.connect`); the source calls it
  /// again for each reconnect and each change of speed. Frames are decoded on
  /// [worker] while it can be used, and on this isolate without one.
  RtsRealtimeSource(
    Stream<SseEvent> Function({required bool live}) connect, {
    required RtsLiveDemand demand,
    this._worker,
    this.sleepDelay = const Duration(seconds: 3),
    super.elapsed,
    super.delay,
  }) : _demand = demand,
       _live = demand.live,
       super(
         connect: () => connect(live: demand.live),
         liveness: const SseLiveness.eventRecency(Duration(seconds: 3)),
         label: 'rts',
         payloadEvent: EarthquakeApi.rtsTopic,
       ) {
    demand.addListener(_onDemand);
  }

  final RtsLiveDemand _demand;

  /// Where frames are decoded, when it can be used; this isolate otherwise.
  final RtsWorkerService? _worker;

  /// How long the demand has to stay released before the feed sleeps.
  final Duration sleepDelay;

  /// The speed the connection was last asked to run at.
  bool _live;
  Timer? _sleepTimer;

  void _onDemand() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_demand.live) {
      _switchTo(live: true);
    } else {
      _sleepTimer = Timer(sleepDelay, () => _switchTo(live: false));
    }
  }

  void _switchTo({required bool live}) {
    if (live == _live) return;
    _live = live;
    renew();
  }

  /// Asleep, a connection with nothing to say is reporting calm — up to the
  /// silence limit, past which the base reports a failure without asking.
  @override
  Rts? get quiet => _live ? null : const Rts();

  @override
  Rts decode(String data) =>
      Rts.fromJson(jsonDecode(data) as Map<String, dynamic>);

  /// The live path when the worker cannot be used. Parses the inflated UTF-8
  /// directly, never building the string (see [decodeRtsJson] and
  /// [SseRealtimeSource.decodeBytes]) — the same parse the worker runs.
  @override
  Rts decodeBytes(Uint8List utf8Json) => decodeRtsJson(utf8Json);

  /// The live path: the whole decode, base64 included, runs on the worker
  /// (see [RtsWorker]).
  @override
  Future<Rts?>? decodeElsewhere(String data) => _worker?.decode(data);

  /// Null: freshness is event-recency (above), not payload age — so clock skew
  /// on the frame's `ts` can't reclassify a live feed.
  @override
  DateTime? timestampOf(Rts value) => null;

  @override
  bool sameData(Rts? a, Rts? b) => sameRtsFrame(a, b);

  @override
  void dispose() {
    _demand.removeListener(_onDemand);
    _sleepTimer?.cancel();
    _sleepTimer = null;
    super.dispose();
  }
}
