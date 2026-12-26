/// The rows of the mesh store as the app sees them: a line of the conversation
/// log, and the utilization samples of this radio and of its neighbours.
library;

/// One line of the conversation log.
class MeshStoredMessage {
  const MeshStoredMessage({
    required this.from,
    required this.channel,
    required this.text,
    required this.timestamp,
    required this.outgoing,
    this.binary = false,
  });

  final int from;
  final int channel;

  /// What to show. A hex dump when [binary].
  final String text;
  final DateTime timestamp;
  final bool outgoing;

  /// The body was not text. Defaulted rather than required because every row
  /// written before the column existed is text by construction — the decoder
  /// that produced them could not represent anything else.
  final bool binary;
}

/// One utilization sample, as the radio reported it.
class MeshMetricSample {
  const MeshMetricSample({
    required this.at,
    this.channelUtilization,
    this.airUtilTx,
    this.batteryPercent,
    this.voltage,
    this.nodesTotal,
    this.nodesOnline,
    this.rxPackets,
    this.txPackets,
    this.lsRx,
    this.lsRxBad,
    this.lsTx,
    this.lsRxDupe,
    this.lsTxRelay,
    this.lsTxRelayCancel,
    this.heapFree,
  });

  final DateTime at;

  /// Share of airtime the radio saw busy, and the share it spent transmitting.
  final double? channelUtilization;
  final double? airUtilTx;
  final int? batteryPercent;

  /// Pack voltage. Percent is the radio's own estimate from this and pins at
  /// 101% on external power; the volts are the measurement, and the only
  /// figure that shows a cell ageing.
  final double? voltage;

  /// How many nodes the radio's database held at this moment, and how many of
  /// them were heard recently enough to count as online. Plotted together this
  /// is the mesh's health over the day — a coverage collapse shows here before
  /// it shows anywhere else.
  final int? nodesTotal;
  final int? nodesOnline;

  /// Packets received/sent since the *previous* sample — deltas, not the
  /// transport's session counters, so the series survives the counters
  /// resetting on a reconnect and each point means "activity in this slice".
  final int? rxPackets;
  final int? txPackets;

  /// The **radio's own** counters over the same slice, also as deltas.
  ///
  /// Not a duplicate of [rxPackets]/[txPackets]: those count what reached the
  /// app over BLE, these count what the modem actually saw. The gap between
  /// them is packets the radio heard on channels we have no key for, plus
  /// anything the BLE queue dropped — which makes the disagreement a
  /// measurement rather than an inconsistency.
  final int? lsRx;

  /// Packets that failed CRC. Climbing while airtime stays flat is
  /// interference; climbing with airtime is congestion.
  final int? lsRxBad;

  final int? lsTx;

  /// Packets discarded as duplicates the mesh had already delivered. Near
  /// zero means this radio is somebody's only path.
  final int? lsRxDupe;

  /// Rebroadcasts this radio performed, and ones it abandoned because another
  /// node got there first.
  final int? lsTxRelay;
  final int? lsTxRelayCancel;

  /// Free heap **at this moment** — a level, not a delta. Its slope across the
  /// day is what forecasts a firmware reboot.
  final int? heapFree;
}

/// One reading from a *neighbouring* node.
///
/// Kept per node rather than aggregated: "the mesh is fine on average" is not
/// something anyone can act on, whereas "that repeater's pack has been falling
/// all afternoon" is.
class MeshNodeMetricSample {
  const MeshNodeMetricSample({
    required this.at,
    required this.node,
    this.battery,
    this.voltage,
    this.snr,
  });

  final DateTime at;
  final int node;
  final int? battery;
  final double? voltage;
  final double? snr;
}
