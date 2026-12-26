/// Maps the `meshtastic_flutter` package's types onto the domain models in
/// `domain/`, and its exceptions onto typed [Failure]s.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:meshtastic_flutter/meshtastic_flutter.dart' as mesh;

/// Maps any transport error to a user-surfaced [Failure].
Failure meshtasticFailure(Object error) => switch (error) {
  mesh.MeshtasticException(:final message) => UnexpectedFailure(message),
  _ => UnexpectedFailure('$error'),
};

/// The package's connection state as the domain names it.
MeshConnectionStatus meshConnectionStatus(mesh.ConnectionStatus status) {
  final state = switch (status.state) {
    mesh.MeshtasticConnectionState.disconnected =>
      MeshConnectionState.disconnected,
    mesh.MeshtasticConnectionState.connecting => MeshConnectionState.connecting,
    mesh.MeshtasticConnectionState.configuring =>
      MeshConnectionState.configuring,
    mesh.MeshtasticConnectionState.connected => MeshConnectionState.connected,
    mesh.MeshtasticConnectionState.error => MeshConnectionState.error,
  };
  return MeshConnectionStatus(
    state: state,
    deviceName: status.deviceName,
    errorMessage: status.errorMessage,
  );
}

/// One node of the radio's node table.
MeshNode meshNode(mesh.NodeInfoWrapper node) {
  return MeshNode(
    num: node.num,
    displayName: node.displayName,
    batteryLevel: node.batteryLevel,
    voltage: node.voltage,
    lastHeard: node.lastHeard,
    latitude: node.latitude,
    longitude: node.longitude,
    snr: node.snr,
    viaMqtt: node.viaMqtt,
    // Meaningless for a node reached over the internet, and the firmware
    // does not clear it — an MQTT node keeps whatever its last RF sighting
    // said, or 0.
    hopsAway: node.viaMqtt ? null : node.hopsAway,
  );
}

/// Every field guarded on its presence test: an old radio that omits one
/// would otherwise report a flawless 0 — no bad packets, no duplicates, a
/// perfect mesh — which is the most misleading possible reading.
MeshLocalStats meshLocalStats(mesh.LocalStats stats) => MeshLocalStats(
  uptime: Duration(seconds: stats.uptimeSeconds),
  rxPackets: stats.numPacketsRx,
  rxBadPackets: stats.numPacketsRxBad,
  txPackets: stats.numPacketsTx,
  rxDupePackets: stats.numRxDupe,
  txRelay: stats.numTxRelay,
  txRelayCanceled: stats.numTxRelayCanceled,
  heapFree: stats.heapFreeBytes,
  heapTotal: stats.heapTotalBytes,
  channelUtilization: stats.hasChannelUtilization()
      ? stats.channelUtilization
      : null,
  airUtilTx: stats.hasAirUtilTx() ? stats.airUtilTx : null,
  nodesOnline: stats.hasNumOnlineNodes() ? stats.numOnlineNodes : null,
  nodesTotal: stats.hasNumTotalNodes() ? stats.numTotalNodes : null,
);

/// Everything [client] knows about the attached radio, or null before the
/// config download names its node.
MeshRadioInfo? meshRadioInfo(mesh.MeshtasticClient client) {
  final nodeNum = client.myNodeNum;
  if (nodeNum == null) return null;
  final node = client.localNode;
  // Live telemetry first: the node-DB copy is a snapshot from connect time
  // and is regularly stale or absent for the radio's own entry, which is
  // exactly the reading a user checks.
  final metrics = client.metricsFor(nodeNum) ?? node?.deviceMetrics;
  final metadata = client.metadata;
  final lora = client.loraConfig;
  return MeshRadioInfo(
    nodeNum: nodeNum,
    longName: node?.longName ?? client.localUser?.longName,
    shortName: node?.shortName ?? client.localUser?.shortName,
    hardware: (metadata?.hwModel ?? node?.hwModel)?.name,
    firmware: metadata?.firmwareVersion,
    role: (metadata?.role ?? node?.role)?.name,
    region: meshRegion(lora),
    modemPreset: lora?.modemPreset.name,
    hopLimit: lora?.hopLimit,
    txPower: lora?.txPower,
    batteryPercent: metrics?.hasBatteryLevel() ?? false
        ? metrics!.batteryLevel
        : null,
    voltage: metrics?.hasVoltage() ?? false ? metrics!.voltage : null,
    channelUtilization: metrics?.hasChannelUtilization() ?? false
        ? metrics!.channelUtilization
        : null,
    airUtilTx: metrics?.hasAirUtilTx() ?? false ? metrics!.airUtilTx : null,
    uptime: metrics?.hasUptimeSeconds() ?? false
        ? Duration(seconds: metrics!.uptimeSeconds)
        : null,
    metricsAt: client.metricsAgeFor(nodeNum),
    isLicensed: node?.isLicensed ?? false,
    hasWifi: metadata?.hasWifi ?? false,
    hasBluetooth: metadata?.hasBluetooth ?? false,
  );
}

/// The radio's channel table, one entry per slot.
List<MeshChannel> meshChannels(mesh.MeshtasticClient client) => [
  for (final (index, channel) in client.channels.indexed)
    MeshChannel(
      index: index,
      name: channel.settings.name,
      psk: channel.settings.psk,
      enabled: channel.role != mesh.Channel_Role.DISABLED,
    ),
];

/// The LoRa region code [lora] is set to, or null without a config.
String? meshRegion(mesh.Config_LoRaConfig? lora) {
  final code = lora?.region;
  if (code == null) return null;
  // The two values anything branches on are pinned to literals rather than
  // `enum.name`: protobuf can be built with `protobuf.omit_enum_names`, which
  // would make every name empty and every radio look mis-regioned.
  return switch (code) {
    mesh.Config_LoRaConfig_RegionCode.TW => 'TW',
    mesh.Config_LoRaConfig_RegionCode.UNSET => 'UNSET',
    _ => code.name,
  };
}

/// When a packet was heard, from the radio's `rx_time` — corrected for the two
/// ways that field lies.
///
/// The stamp is the **radio's** clock, which DPIP does not set and which no
/// firmware guarantees. Two failures matter:
///
/// * **Zero** — the radio has no time source at all. Dating the message to
///   1970 is most visible on the backlog replayed after a reconnect.
/// * **The future** — an RTC inherited from a mis-set phone, or from a mesh
///   peer. A future stamp poisons everything downstream that assumes time only
///   moves forward: the unread cursor parks ahead of anything that can ever
///   arrive (so the conversation reads as fully read, permanently), and the
///   message sorts above replies written after it.
///
/// A small allowance absorbs ordinary skew and the trip over BLE; beyond that
/// the radio is not telling us when, so we use when *we* heard it.
DateTime receivedAt(int rxTimeSeconds, {DateTime Function()? now}) {
  final wall = (now ?? () => AppTime.utc.toLocal())();
  if (rxTimeSeconds <= 0) return wall;
  final stamped = DateTime.fromMillisecondsSinceEpoch(rxTimeSeconds * 1000);
  return stamped.isAfter(wall.add(rxTimeSkewAllowance)) ? wall : stamped;
}

/// How far ahead of us a radio's clock may be before we stop believing it.
const Duration rxTimeSkewAllowance = Duration(minutes: 5);
