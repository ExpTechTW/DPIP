/// The nodes of the LoRa mesh, and the path a traceroute finds to one.
library;

/// A node on the mesh (the local radio or any heard neighbor).
class MeshNode {
  const MeshNode({
    required this.num,
    required this.displayName,
    this.batteryLevel,
    this.voltage,
    this.lastHeard,
    this.latitude,
    this.longitude,
    this.snr = 0,
    this.viaMqtt = false,
    this.hopsAway,
  });

  /// Node id (radio number, hex elsewhere in the mesh UI).
  final int num;

  final String displayName;
  final int? batteryLevel;

  /// Pack voltage, when the node reports it. Battery *percent* is the radio's
  /// own estimate from this figure and reads 101% on external power; the volts
  /// are the raw measurement and the only one that shows a cell ageing.
  final double? voltage;
  final DateTime? lastHeard;
  final double? latitude;
  final double? longitude;
  final double snr;

  /// Heard only through an MQTT bridge — over the internet rather than over
  /// the air. Such a node may be on the other side of the world, so it is not
  /// evidence of radio reach.
  final bool viaMqtt;

  /// How many relays the node's last packet crossed to reach us — 0 for a
  /// direct neighbour, null when the radio does not know.
  ///
  /// Free: the firmware derives it from the plaintext LoRa header of packets
  /// it already heard, so it costs no transmission at all. It is a sample from
  /// the last packet, not a property of the node — a node whose path changes
  /// reports a different number without anything else changing.
  ///
  /// Null is *unknown*, never 0. A node running firmware older than the field,
  /// or one heard only through MQTT, has no hop distance; showing those as
  /// direct neighbours would overstate reach exactly where it matters.
  final int? hopsAway;
}

/// One hop of a traced route.
class MeshRouteHop {
  const MeshRouteHop({required this.num, this.snr});

  /// Node id (hex elsewhere in the mesh UI). `0xFFFFFFFF` marks a hop the
  /// route crossed but could not name — its firmware predates the route
  /// fields, or it lacks the channel key.
  final int num;

  /// The signal this hop received the probe with, in dB. Null when the hop's
  /// firmware predates per-hop SNR (or the lists were a different length).
  final double? snr;
}

/// The path a traceroute found, in both directions.
///
/// LoRa links are asymmetric, which is why the route back is recorded
/// separately — the way back can differ from the way there.
class MeshRoute {
  const MeshRoute({
    required this.towards,
    required this.back,
    required this.target,
  });

  /// Nothing came back (a decode failure, or no reply at all).
  const MeshRoute.none() : towards = const [], back = const [], target = null;

  /// Origin → destination, both endpoints included.
  ///
  /// The wire carries only the hops *between* them — see [decodeMeshRoute],
  /// which puts the ends back. So a direct neighbour is a two-entry list, not
  /// an empty one.
  final List<MeshRouteHop> towards;

  /// Destination → origin (only firmware ≥ 2.5 records it), same convention.
  final List<MeshRouteHop> back;

  /// The node the probe reached — taken from the reply's sender, not guessed
  /// from the hop list.
  ///
  /// It cannot be read off [towards]: the wire's route excludes both
  /// endpoints, so the last entry there is the final *relay* on a multi-hop
  /// path and nothing at all on a direct one.
  final int? target;

  /// Relays between the two ends — 0 for a direct neighbour.
  int get relayCount => towards.length < 2 ? 0 : towards.length - 2;
}
