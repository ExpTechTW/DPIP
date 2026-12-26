/// One traceroute probe over the mesh: sending it, waiting for its answer, and
/// the radio's own throttle between two probes.
library;

import 'dart:async';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:flutter/foundation.dart';

/// Traceroute state shared by the sheet's button and the dashed overlay.
///
/// Exactly one of the three readings is set at a time: [tracing] while a
/// probe is in flight, [result] when the destination answered, [failed]
/// when the send failed or the reply never came.
class MeshRouteState {
  const MeshRouteState({
    this.target,
    this.result,
    this.failed = false,
    this.reason,
  });

  const MeshRouteState.none() : this();

  /// The node being probed right now, or null.
  final int? target;

  /// The path the last probe found, or null.
  final MeshRoute? result;

  /// The last probe failed or timed out.
  final bool failed;

  /// What the radio said was wrong, when it said anything — a rate limit, a
  /// refusal. Null for a plain timeout, which is silence rather than an
  /// answer.
  final String? reason;

  bool get tracing => target != null;
}

/// Sends the mesh layer's probes and follows each one to its answer, its
/// refusal or its timeout.
class MeshTraceController {
  MeshTraceController(this._service, {required this._onRoute});

  final MeshtasticService _service;

  /// Called when an answer has landed in [routeState], to draw its path.
  final VoidCallback _onRoute;

  /// Traceroute in flight or its latest result — the sheet's button reads it,
  /// the overlay draws it.
  final ValueNotifier<MeshRouteState> _routeState = ValueNotifier(
    const MeshRouteState.none(),
  );

  /// Traceroute state for the sheet's button and the dashed overlay.
  ValueListenable<MeshRouteState> get routeState => _routeState;

  StreamSubscription<MeshRoute>? _routeSub;
  StreamSubscription<MeshNotice>? _noticeSub;
  StreamSubscription<MeshConnectionStatus>? _linkSub;
  Timer? _routeTimeout;

  /// Whether the radio is attached right now — a probe needs it, so the sheet
  /// disables the button without it rather than offering an action that can
  /// only fail.
  ///
  /// Seeded from the transport rather than waiting for the first status
  /// event, so a sheet opened on an already-connected radio is not briefly
  /// greyed out.
  late final ValueNotifier<bool> _connected = ValueNotifier(
    _service.isConnected,
  );

  /// Live view of [_connected] for the sheet.
  ValueListenable<bool> get connected => _connected;

  /// Seconds left before the radio will accept another probe; 0 when free.
  ///
  /// The firmware throttles `TRACEROUTE_APP` from the phone to one every 30 s
  /// and refuses the rest outright, so without this the button is live and the
  /// answer to pressing it is a refusal. Counting down instead turns a hidden
  /// rule into a visible wait.
  final ValueNotifier<int> _traceCooldown = ValueNotifier(0);

  ValueListenable<int> get traceCooldown => _traceCooldown;

  Timer? _cooldownTicker;

  /// The firmware's throttle (`PhoneAPI`, one traceroute per 30 s).
  static const int _cooldownSeconds = 30;

  /// The id of the probe in flight — how a reply, or the radio's refusal, is
  /// told apart from one belonging to an earlier probe or another app.
  int? _probeId;

  /// How long a probe may take before it counts as lost.
  ///
  /// Both legs cross the mesh and each hop re-floods with its own random
  /// backoff, so a 3-hop round trip on a slow modem preset is tens of
  /// seconds; the reference clients scale their wait with the hop limit up to
  /// ~80 s. (An earlier note here blamed the firmware's 10 s tracking window
  /// and 30 s cooldown, but those govern the radio's *own screen* — a probe
  /// from the phone reaches the mesh by another path and touches neither.)
  static const Duration _traceTimeout = Duration(seconds: 60);

  /// Sends a traceroute probe to [nodeNum] and watches for the reply.
  ///
  /// One probe at a time (the firmware itself is on a 30 s cooldown): a
  /// second tap while one is in flight is ignored, and the send failing or
  /// the reply not arriving both land in [MeshRouteState.failed].
  Future<void> start(int nodeNum) async {
    if (_routeState.value.tracing) return;
    _listenRoutes();
    _probeId = null;
    _routeState.value = MeshRouteState(target: nodeNum);
    final result = await _service.traceRoute(nodeNum);
    _routeTimeout?.cancel();
    if (result is Err) {
      _routeState.value = const MeshRouteState(failed: true);
      return;
    }
    _probeId = result.valueOrNull;
    // The radio took it, so its throttle clock just started — begin counting
    // before the user can press again, not after the refusal.
    _startCooldown();
    _routeTimeout = Timer(_traceTimeout, _giveUp);
  }

  /// Runs the visible countdown to when the radio will accept another probe.
  ///
  /// A local countdown cannot be exact — the radio's clock also advances for
  /// traceroutes *other* clients send, which we never see — so it is the upper
  /// bound, restarted whenever the radio tells us it refused. Being a few
  /// seconds pessimistic costs a wait; being optimistic costs a refusal, which
  /// is what this exists to stop.
  ///
  /// Seconds counted down here rather than a wall-clock deadline: a device
  /// clock that moves mid-probe would otherwise jump the countdown.
  void _startCooldown() {
    _traceCooldown.value = _cooldownSeconds;
    _cooldownTicker?.cancel();
    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (ticker) {
      final left = _traceCooldown.value - 1;
      _traceCooldown.value = left > 0 ? left : 0;
      if (left <= 0) ticker.cancel();
    });
  }

  /// Picks up the reply, and anything the radio says about the probe —
  /// subscribed lazily so an unvisited mesh page never pays for the streams.
  void _listenRoutes() {
    _routeSub ??= _service.routeStream.listen((route) {
      // Only the answer to the probe on screen. Another node's reply, or a
      // late one from a probe already given up on, would otherwise redraw the
      // map with a path that answers a different question.
      if (route.target != _routeState.value.target) return;
      _routeTimeout?.cancel();
      _routeState.value = MeshRouteState(result: route);
      _onRoute();
    });
    _noticeSub ??= _service.noticeStream.listen((notice) {
      // The radio refusing to send is an answer, and a faster one than the
      // timeout: it names the reason ("TraceRoute can only be sent once every
      // 30 seconds") instead of leaving a minute of spinner and a bare "no
      // reply" that blames the mesh for something the radio did.
      if (!_routeState.value.tracing || notice.replyId != _probeId) return;
      _routeTimeout?.cancel();
      _routeState.value = MeshRouteState(failed: true, reason: notice.message);
      // Refused means the packet never went out, so the radio's clock did not
      // restart — but we cannot see how much of it is left (another client's
      // probe may have started it). A full window is the safe bound.
      _startCooldown();
    });
  }

  /// Tracks whether the radio is attached, for the sheet's trace button.
  ///
  /// Subscribed on render rather than in the constructor for the same reason
  /// the route streams are: a map the user never opens pays nothing.
  void watchLink() {
    _connected.value = _service.isConnected;
    _linkSub ??= _service.connectionStream.listen((status) {
      final connected = status.state == MeshConnectionState.connected;
      if (_connected.value != connected) _connected.value = connected;
      // A probe cannot survive the radio going away — its answer had to come
      // back over that link.
      if (!connected && _routeState.value.tracing) {
        _routeTimeout?.cancel();
        _routeState.value = const MeshRouteState(failed: true);
      }
      // A different radio has its own throttle clock, and this one's is
      // unknowable after a drop — either way the count we were showing is
      // about a link that no longer exists.
      if (!connected) {
        _cooldownTicker?.cancel();
        _traceCooldown.value = 0;
      }
    });
  }

  /// The probe's time ran out. Guarded on [MeshRouteState.tracing] so a timer
  /// that fires just after an answer landed cannot erase it.
  void _giveUp() {
    if (!_routeState.value.tracing) return;
    _routeState.value = const MeshRouteState(failed: true);
  }

  /// Stops waiting for an answer, and lets the radio's streams go unless a
  /// probe is in flight.
  Future<void> release() async {
    _routeTimeout?.cancel();
    // A probe in flight survives a style rebuild: the subscriptions are the
    // only way its answer can arrive, and the base map reloading (a layer
    // switch, a theme change) is not the user abandoning the trace.
    if (_routeState.value.tracing) return;
    _routeState.value = const MeshRouteState.none();
    await _routeSub?.cancel();
    await _noticeSub?.cancel();
    _routeSub = null;
    _noticeSub = null;
    await _linkSub?.cancel();
    _linkSub = null;
  }
}
