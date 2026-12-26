/// BLE transport for [MeshtasticService] backed by the `meshtastic_flutter`
/// package (`MeshtasticClient` over `flutter_blue_plus`).
///
/// Together with the files beside it it owns every mapping between the
/// package's types and the domain models in `domain/` (`meshtastic_mapping.dart`,
/// `mesh_traceroute.dart`), and converts transport exceptions into typed
/// [Failure]s — no `MeshtasticException` or protobuf type leaks above this
/// folder. Bluetooth permissions and the adapter are `mesh_bluetooth_setup.dart`,
/// writes to the radio's settings `mesh_radio_settings.dart`.
///
/// The client is created lazily on first use so importing the transport costs
/// nothing at startup; a device handle maps by its BLE `remoteId`, which
/// [scanForDevices] captures while scanning.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/data/mesh_bluetooth_setup.dart';
import 'package:dpip/core/meshtastic/data/mesh_radio_settings.dart';
import 'package:dpip/core/meshtastic/data/mesh_traceroute.dart';
import 'package:dpip/core/meshtastic/data/mesh_traffic_counter.dart';
import 'package:dpip/core/meshtastic/data/meshtastic_log_bridge.dart';
import 'package:dpip/core/meshtastic/data/meshtastic_mapping.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_blue_plus/flutter_blue_plus.dart'
    show BluetoothAdapterState, BluetoothDevice, FlutterBluePlus, Guid;
import 'package:meshtastic_flutter/meshtastic_flutter.dart' as mesh;

/// The Meshtastic BLE service, needed to ask iOS which peripherals are already
/// connected (it refuses an unfiltered query for privacy reasons).
const String _meshtasticServiceUuid = '6ba1b218-15a8-461f-9fa8-5dcae273eafd';

/// Production impl: talks BLE to a Meshtastic radio.
class MeshtasticClientImpl implements MeshtasticService {
  MeshtasticClientImpl({
    mesh.MeshtasticClient? client,
    Future<bool> Function()? debugBluetoothSupported,
    Stream<BluetoothAdapterState>? debugAdapterStates,
    Duration debugAdapterTimeout = const Duration(seconds: 8),
    List<BluetoothDevice> Function()? debugConnectedDevices,
    Future<List<BluetoothDevice>> Function(List<Guid>)? debugSystemDevices,
    // `client` stays public. `this._client` would hide the seam from tests,
    // and the field is reassigned the first time the radio is created.
    // ignore: prefer_initializing_formals
  }) : _client = client,
       _bluetooth = MeshBluetoothSetup(
         bluetoothSupported: debugBluetoothSupported,
         adapterStates: debugAdapterStates,
         adapterTimeout: debugAdapterTimeout,
       ),
       _connectedDevices = debugConnectedDevices,
       _systemDevices = debugSystemDevices;

  mesh.MeshtasticClient? _client;
  final MeshBluetoothSetup _bluetooth;
  final List<BluetoothDevice> Function()? _connectedDevices;
  final Future<List<BluetoothDevice>> Function(List<Guid>)? _systemDevices;

  /// How long a channel write waits for the radio to read the slot back.
  ///
  /// Eight seconds in production: a managed-mode radio never replies, and
  /// that silence is the signal. Tests shorten it so the timeout branch does
  /// not wait out the real window.
  @visibleForTesting
  Duration channelConfirmTimeout = const Duration(seconds: 8);

  final MeshtasticLogBridge _logBridge = MeshtasticLogBridge();
  final Map<String, BluetoothDevice> _devicesById = {};
  MeshConnectionStatus? _lastConnectionLog;

  final StreamController<MeshTraffic> _trafficController =
      StreamController<MeshTraffic>.broadcast();
  final MeshTrafficCounter _counter = MeshTrafficCounter();

  bool _rxHooked = false;

  mesh.MeshtasticClient get _c {
    _logBridge.install();
    final existing = _client;
    final client =
        existing ?? mesh.MeshtasticClient(now: () => AppTime.utc.toLocal());
    // Every timestamp the transport stamps comes from the calibrated clock,
    // not the device's. The 24-hour retention window and the chart axes are
    // computed against `AppTime`, so a device clock that is off by three hours
    // would file each reading three hours out of place — the retention would
    // drop rows that are not old yet, and "last reading" would show the
    // offset instead of the age.
    _client = client;
    if (!_rxHooked) {
      _rxHooked = true;
      // Counted here, from one permanent subscription — not inside the mapped
      // public streams, which run once per listener (and not at all when
      // nobody is listening). Never cancelled: the client lives as long as
      // the app does, and the counters are session totals.
      client.packetStream.listen(_countRx);
    }
    return client;
  }

  void _countRx(mesh.MeshPacketWrapper packet) {
    final decoded = packet.decoded;
    _counter.recordRx(
      portnum: decoded?.portnum.value,
      bytes: decoded?.payload.length ?? packet.encrypted?.length ?? 0,
    );
    _publishTraffic();
  }

  void _countTx(int bytes) {
    _counter.recordTx(bytes: bytes);
    _publishTraffic();
  }

  void _publishTraffic() {
    if (_trafficController.hasListener) _trafficController.add(traffic);
  }

  @override
  Future<Result<void>> initialize() => _bluetooth.prepare();

  @override
  Stream<MeshDevice> scanForDevices({
    Duration timeout = const Duration(seconds: 10),
  }) async* {
    final init = await initialize();
    if (init case Err(:final failure)) {
      throw StateError(failure.message);
    }
    Log.info('meshtastic scan: starting (timeout ${timeout.inSeconds}s)');
    try {
      // The package re-advertises each radio on every scan batch — report a
      // device once per scan, or the log and UI get the same radio N times.
      final seen = <String>{};
      await for (final device in _c.scanForDevices(timeout: timeout)) {
        final id = device.remoteId.toString();
        if (!seen.add(id)) continue;
        _devicesById[id] = device;
        Log.info('meshtastic scan: found "${device.platformName}" ($id)');
        yield MeshDevice(id: id, name: device.platformName);
      }
      Log.info('meshtastic scan: finished');
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic scan');
      rethrow;
    }
  }

  @override
  Future<Result<void>> connect(MeshDevice device) async {
    // A device from a scan carries its handle; anything else (a saved radio
    // being picked back up) goes through the id path.
    final handle = _devicesById[device.id];
    if (handle == null) return connectToId(device.id);
    Log.info(
      'meshtastic connect: connecting to "${device.name}" (${device.id})',
    );
    return _connect(() => _c.connectToDevice(handle), device.id);
  }

  @override
  Future<Result<void>> connectToId(String id) {
    Log.info('meshtastic connect: connecting by id ($id)');
    return _connect(() => _c.connectToId(id), id);
  }

  Future<Result<void>> _connect(
    Future<void> Function() attempt,
    String id,
  ) async {
    // Permissions and a settled, powered-on adapter first: a connect issued
    // before CoreBluetooth is up fails in a way that looks like a missing
    // radio. Matters most on the bootstrap reconnect, which runs while the
    // Bluetooth stack is still starting.
    final init = await initialize();
    if (init case Err()) return init;
    try {
      // A link this process still holds (a previous session, a half-torn-down
      // connection) makes the GATT calls fail in confusing ways — drop it
      // first. A link held by *another app* can't be dropped from here; that
      // is what `linkOwner` reports so the UI can tell the user.
      await _dropOurLink(id);
      await attempt();
      Log.info('meshtastic connect: done');
      return const Ok(null);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic connect');
      return Err(meshtasticFailure(error));
    }
  }

  Future<void> _dropOurLink(String id) async {
    for (final device
        in _connectedDevices?.call() ?? FlutterBluePlus.connectedDevices) {
      if (device.remoteId.toString() != id) continue;
      Log.info('meshtastic connect: dropping our stale link to $id');
      try {
        await device.disconnect();
      } catch (error, stackTrace) {
        Log.handle(error, stackTrace, 'meshtastic drop stale link');
      }
    }
  }

  @override
  Future<MeshLinkOwner> linkOwner(String deviceId) async {
    final ours = _connectedDevices?.call() ?? FlutterBluePlus.connectedDevices;
    if (ours.any((d) => d.remoteId.toString() == deviceId)) {
      return MeshLinkOwner.thisApp;
    }
    try {
      // Both platforms report links opened by *any* app here (iOS needs the
      // service filter for privacy; Android ignores it).
      final serviceIds = [Guid(_meshtasticServiceUuid)];
      final system =
          await (_systemDevices?.call(serviceIds) ??
              FlutterBluePlus.systemDevices(serviceIds));
      final held = system.any((d) => d.remoteId.toString() == deviceId);
      if (held) {
        Log.warning('meshtastic: $deviceId is already held by another app');
      }
      return held ? MeshLinkOwner.otherApp : MeshLinkOwner.free;
    } catch (error, stackTrace) {
      // Never let a diagnostic block a connection attempt.
      Log.handle(error, stackTrace, 'meshtastic linkOwner');
      return MeshLinkOwner.free;
    }
  }

  @override
  Future<Result<void>> disconnect() async {
    try {
      await _c.disconnect();
      return const Ok(null);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic disconnect');
      return Err(meshtasticFailure(error));
    }
  }

  @override
  Future<Result<void>> sendText(String text, {int channel = 0}) async {
    try {
      final bytes = utf8.encode(text);
      Log.info('meshtastic send: channel=$channel bytes=${bytes.length}');
      await _c.sendTextMessage(text, channel: channel);
      _countTx(bytes.length);
      Log.info('meshtastic send: done');
      return const Ok(null);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic sendText');
      return Err(meshtasticFailure(error));
    }
  }

  @override
  Stream<MeshConnectionStatus> get connectionStream =>
      _c.connectionStream.map((status) {
        final mapped = meshConnectionStatus(status);
        // The package emits `disconnected` twice back-to-back on connect (its
        // own disconnect() plus the BLE state listener) — log the transition
        // once; the UI still receives every event.
        final last = _lastConnectionLog;
        if (last == null ||
            last.state != mapped.state ||
            last.errorMessage != mapped.errorMessage) {
          _lastConnectionLog = mapped;
          Log.info(
            'meshtastic connection: ${mapped.state.name}'
            '${status.deviceName != null ? ' (${status.deviceName})' : ''}'
            '${status.errorMessage != null ? ' — ${status.errorMessage}' : ''}',
          );
        }
        return mapped;
      });

  @override
  Stream<MeshNode> get nodeStream => _c.nodeStream.map(meshNode);

  @override
  /// Text messages, with anything whose channel is a *hash* rather than an
  /// index dropped — see [isMeshChannelIndex].
  ///
  /// Today `isTextMessage` is false without a `decoded` payload, so an
  /// undecryptable packet cannot reach here and this guard never fires. It is
  /// here because the cost of that changing is silent: a hash reads as a
  /// perfectly ordinary channel number, so the symptom is not an error but a
  /// conversation called "CH242" appearing in the chat list and the
  /// notification shade, with nothing anywhere objecting.
  Stream<MeshMessage> get messageStream => _c.packetStream
      .where((packet) => packet.isTextMessage)
      .where(_hasChannelIndex)
      .map((packet) {
        final payload = packet.decoded?.payload ?? const [];
        // utf8, not String.fromCharCodes — multi-byte CJK survives. Strict,
        // not `allowMalformed`: a body that is not UTF-8 becomes a hex dump
        // here, because this is the last place that still has the bytes.
        final (text, binary) = MeshPayload.render(payload);
        // `bytes` distinguishes "the radio sent an empty body" from "the body
        // arrived but the UI didn't render it" — a blank row is otherwise
        // indistinguishable from a rendering bug.
        Log.info(
          'meshtastic message: from #${packet.from.toRadixString(16)} '
          'ch=${packet.channel} bytes=${payload.length} rxTime=${packet.rxTime} '
          '${binary ? 'binary' : '"$text"'}',
        );
        return MeshMessage(
          from: packet.from,
          channel: packet.channel,
          text: text,
          timestamp: receivedAt(packet.rxTime),
          binary: binary,
        );
      });

  @override
  /// Decoded app payloads. Same channel guard as [messageStream] — the DPIP
  /// gateway filters on `packet.channel == dpipChannel`, so a hash colliding
  /// with the DPIP slot would let a foreign mesh's traffic through the
  /// envelope check.
  Stream<MeshDataPacket> get dataStream => _c.packetStream
      .where((packet) => packet.decoded != null)
      .where(_hasChannelIndex)
      .map((packet) {
        return MeshDataPacket(
          from: packet.from,
          channel: packet.channel,
          portnum: packet.decoded!.portnum.value,
          payload: packet.decoded!.payload,
          timestamp: receivedAt(packet.rxTime),
        );
      });

  @override
  Future<Result<int>> sendData({
    required int portnum,
    required List<int> payload,
    int channel = 0,
    int? destination,
    bool wantAck = false,
    bool wantResponse = false,
  }) async {
    final port = mesh.PortNum.valueOf(portnum);
    if (port == null) {
      return Err(UnexpectedFailure('Unknown Meshtastic port $portnum'));
    }
    if (payload.length > MeshPorts.maxPayloadBytes) {
      return Err(
        UnexpectedFailure(
          'Payload of ${payload.length} B exceeds the '
          '${MeshPorts.maxPayloadBytes} B mesh frame',
        ),
      );
    }
    try {
      final id = await _c.sendData(
        portnum: port,
        payload: payload,
        channel: channel,
        destination: destination,
        // The radio's own configured limit, not a constant: a mesh set to 5
        // hops was still being probed 3 deep, and the node 4 hops out simply
        // never answered.
        hopLimit: _c.loraConfig?.hopLimit,
        wantAck: wantAck,
        wantResponse: wantResponse,
      );
      _countTx(payload.length);
      return Ok(id);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic sendData');
      return Err(meshtasticFailure(error));
    }
  }

  @override
  Future<Result<int>> traceRoute(int nodeNum) {
    final probe = traceRouteProbe(nodeNum, _c.nodes[nodeNum]?.channel);
    return sendData(
      portnum: MeshPorts.traceroute,
      payload: probe.payload,
      channel: probe.channel,
      destination: probe.destination,
      // Both legs are retransmitted until confirmed — the reply inherits
      // `wantAck` from the request (`MeshModule::setReplyTo`), so sending
      // without it makes a multi-hop probe *and* its answer single-shot.
      // Every official client sets it.
      wantAck: true,
      wantResponse: true,
    );
  }

  @override
  Future<Result<bool>> setRadioTime(DateTime utc) =>
      MeshRadioSettingsWriter(_c).setRadioTime(utc);

  @override
  Stream<MeshLocalStats> get localStatsStream =>
      _c.localStatsStream.map(meshLocalStats);

  @override
  MeshLocalStats? get localStats {
    final stats = _c.localStats;
    return stats == null ? null : meshLocalStats(stats);
  }

  @override
  Stream<MeshNotice> get noticeStream => _c.noticeStream.map(
    (notice) => MeshNotice(
      replyId: notice.replyId,
      message: notice.message,
      isError: notice.level.value >= mesh.LogRecord_Level.ERROR.value,
    ),
  );

  @override
  Stream<MeshRoute> get routeStream => _c.packetStream
      .where((packet) {
        if (packet.decoded?.portnum != mesh.PortNum.TRACEROUTE_APP) {
          return false;
        }
        // Logged before the filter decides, not after: when a trace comes back
        // empty the only question worth answering is whether the reply reached
        // Dart at all, and a line that only prints for packets we accepted
        // cannot answer it.
        Log.debug(
          'meshtastic traceroute rx: from=${packet.from.toRadixString(16)} '
          'to=${packet.to.toRadixString(16)} '
          'reqId=${packet.decoded!.requestId} '
          'me=${_c.myNodeNum?.toRadixString(16)} '
          'bytes=${packet.decoded!.payload.length}',
        );
        return isTraceRouteReply(
          portnum: packet.decoded!.portnum.value,
          requestId: packet.decoded!.requestId,
          to: packet.to,
          myNodeNum: _c.myNodeNum,
        );
      })
      .map(
        (packet) => decodeMeshRoute(
          packet.decoded!.payload,
          // We sent the probe, so we are the origin; the answer comes from
          // the node it reached.
          origin: _c.myNodeNum!,
          destination: packet.from,
        ),
      );

  @override
  MeshTraffic get traffic => _counter.snapshot;

  @override
  Stream<MeshTraffic> get trafficStream => _trafficController.stream;

  @override
  MeshRadioInfo? get radioInfo => meshRadioInfo(_c);

  /// Whether a packet's `channel` field is an index this app can key on.
  ///
  /// Logged at debug when it is not: on a busy mesh this fires for every
  /// foreign encrypted packet, so it must not be a warning.
  bool _hasChannelIndex(mesh.MeshPacketWrapper packet) {
    if (isMeshChannelIndex(packet.channel)) return true;
    Log.debug(
      'meshtastic: dropping packet with channel ${packet.channel} — '
      'that is a channel hash, not an index',
    );
    return false;
  }

  @override
  List<MeshChannel> get channels => meshChannels(_c);

  @override
  String? get region => meshRegion(_c.loraConfig);

  @override
  int? get myNodeNum => _c.myNodeNum;

  @override
  Future<Result<int>> ensureChannel(MeshChannelSpec spec) async {
    if (!isConnected) {
      return const Err(UnexpectedFailure('Radio not connected'));
    }
    return MeshRadioSettingsWriter(_c)
        .ensureChannel(spec, confirmTimeout: channelConfirmTimeout);
  }

  @override
  Future<Result<void>> applyRegion(String region) async {
    if (!isConnected) {
      return const Err(UnexpectedFailure('Radio not connected'));
    }
    return MeshRadioSettingsWriter(_c).applyRegion(region);
  }

  @override
  bool get isConnected => _c.isConnected && _c.isConfigured;
}
