/// What the attached radio reports about itself: who it is, its channel table,
/// its packet counters, and what it refused.
library;

/// A snapshot of the attached radio: who it is, what it runs, how it's doing.
class MeshRadioInfo {
  const MeshRadioInfo({
    required this.nodeNum,
    this.longName,
    this.shortName,
    this.hardware,
    this.firmware,
    this.role,
    this.region,
    this.modemPreset,
    this.hopLimit,
    this.txPower,
    this.batteryPercent,
    this.voltage,
    this.channelUtilization,
    this.airUtilTx,
    this.uptime,
    this.metricsAt,
    this.isLicensed = false,
    this.hasWifi = false,
    this.hasBluetooth = false,
  });

  /// The radio's own node number.
  final int nodeNum;

  final String? longName;
  final String? shortName;

  /// Board model (`HELTEC_V3`, `TBEAM`…) and firmware version string.
  final String? hardware;
  final String? firmware;

  /// Device role (`CLIENT`, `ROUTER`…).
  final String? role;

  /// LoRa region and modem preset — what decides who can hear this radio.
  final String? region;
  final String? modemPreset;
  final int? hopLimit;
  final int? txPower;

  /// Battery charge. A mains-powered radio reports 101; callers should show
  /// that as "plugged in" rather than a percentage.
  final int? batteryPercent;
  final double? voltage;

  /// Share of airtime seen busy, and share this radio spent transmitting —
  /// the two numbers that say whether the mesh around it is congested.
  final double? channelUtilization;
  final double? airUtilTx;

  final Duration? uptime;

  /// When the battery/airtime figures above were last reported. A charge
  /// reading without its age is worse than none — the radio only broadcasts
  /// telemetry every few minutes, so a stale number looks live.
  final DateTime? metricsAt;

  final bool isLicensed;
  final bool hasWifi;
  final bool hasBluetooth;

  /// Whether the radio is running off external power rather than a battery.
  bool get isPluggedIn => (batteryPercent ?? 0) > 100;
}

/// How many channel slots a Meshtastic radio has. Fixed by the firmware
/// (`MAX_NUM_CHANNELS`).
const int meshChannelSlots = 8;

/// Whether [value] can be a channel **index** rather than a channel **hash**.
///
/// `MeshPacket.channel` carries two different things depending on the packet:
///
/// * On a packet the radio could decrypt, it is the channel index — `0`–`7`.
/// * On one it could **not**, it is the channel *hash*: a single byte derived
///   from the channel's name and key, which is how a receiver decides which of
///   its channels is worth trying. Anything from `0` to `255`.
///
/// So a foreign mesh's traffic arrives claiming channel 242, 92, 227 — real
/// values seen on air — and any code that reads the field as an index invents
/// conversations, badges and notification titles for channels that do not
/// exist ("CH242"). The two cases are indistinguishable from the number alone,
/// which is why this is a named check rather than an inline `< 8`.
///
/// A hash *can* land in `0`–`7` by coincidence; that is unavoidable and
/// harmless, because a packet that reaches app code at all is one the radio
/// already decrypted.
bool isMeshChannelIndex(int value) => value >= 0 && value < meshChannelSlots;

/// A channel slot on the radio.
class MeshChannel {
  const MeshChannel({
    required this.index,
    required this.name,
    required this.psk,
    required this.enabled,
  });

  final int index;
  final String name;

  /// Pre-shared key. A single byte is Meshtastic shorthand for a well-known
  /// key (`0x01` = the default key, base64 `AQ==`).
  final List<int> psk;

  /// Whether the slot is in use (role != DISABLED).
  final bool enabled;
}

/// The channel DPIP wants to exist on the radio.
class MeshChannelSpec {
  const MeshChannelSpec({required this.name, required this.psk});

  final String name;
  final List<int> psk;
}

/// Packets in and out since the app started, counted at the transport — one
/// place, whether or not anything is listening to a stream.
class MeshTraffic {
  const MeshTraffic({
    this.rxPackets = 0,
    this.txPackets = 0,
    this.rxBytes = 0,
    this.txBytes = 0,
    this.rxUndecoded = 0,
    this.rxByPort = const {},
    this.lastRx,
    this.lastTx,
  });

  final int rxPackets;
  final int txPackets;

  /// Payload bytes, not frame bytes — the transport never sees the on-air
  /// size, so this is what it can honestly report.
  final int rxBytes;
  final int txBytes;

  /// Packets the radio couldn't decrypt (a channel this radio has no key
  /// for). They still prove the link is alive, which is why they're counted.
  final int rxUndecoded;

  /// Received packet count per app port, for the diagnostics panel.
  ///
  /// Inbound only, deliberately: what arrives comes from every app on the
  /// mesh, so the breakdown says something. What leaves is only ever ours —
  /// chat and DPIP — and the totals already cover it.
  final Map<int, int> rxByPort;

  final DateTime? lastRx;
  final DateTime? lastTx;

  bool get isEmpty => rxPackets == 0 && txPackets == 0;
}

/// The attached radio's counters, cumulative since it booted.
///
/// Every field is a running total, so a consumer wants the *difference*
/// between two samples — and must check [uptime] first, because a reboot
/// zeroes the lot and a naive subtraction turns that into a huge negative
/// spike.
class MeshLocalStats {
  const MeshLocalStats({
    required this.uptime,
    required this.rxPackets,
    required this.rxBadPackets,
    required this.txPackets,
    required this.rxDupePackets,
    required this.txRelay,
    required this.txRelayCanceled,
    required this.heapFree,
    required this.heapTotal,
    this.channelUtilization,
    this.airUtilTx,
    this.nodesOnline,
    this.nodesTotal,
  });

  /// Time since boot — the reset detector. Going backwards between samples
  /// means every other counter restarted too.
  final Duration uptime;

  /// Packets the modem demodulated, including ones the phone never saw.
  final int rxPackets;

  /// Packets that failed their CRC. Rising while channel utilization is flat
  /// is interference, not congestion — nothing else separates the two.
  final int rxBadPackets;

  final int txPackets;

  /// Packets discarded because the mesh had already delivered them. Near zero
  /// means this radio sits on a single-path edge; high means dense, redundant
  /// coverage. That ratio *is* the resilience of its physical position.
  final int rxDupePackets;

  /// Packets this radio rebroadcast for the mesh.
  final int txRelay;

  /// Rebroadcasts abandoned because someone else got there first. A low share
  /// means this radio is the only path — the mesh depends on it; a high share
  /// means it is redundant.
  final int txRelayCanceled;

  final int heapFree;
  final int heapTotal;

  final double? channelUtilization;
  final double? airUtilTx;
  final int? nodesOnline;
  final int? nodesTotal;
}

/// Something the radio refused, limited or warned about.
///
/// [replyId] is the id of the packet it is about — match it against what
/// `MeshtasticService.sendData` returned to know whether it concerns you. It
/// is 0 for an unsolicited notice.
class MeshNotice {
  const MeshNotice({
    required this.replyId,
    required this.message,
    required this.isError,
  });

  final int replyId;
  final String message;

  /// Error rather than warning/info — the firmware's own severity.
  final bool isError;
}
