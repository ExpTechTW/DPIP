/// The wire form of a traceroute: the probe we send, telling our reply from
/// the traceroute traffic the mesh carries past us, and decoding the path.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:meshtastic_flutter/meshtastic_flutter.dart' as mesh;

/// The wire form of a traceroute probe for [nodeNum], last heard on
/// [nodeChannel] (null when the node DB has no entry).
///
/// Every field here is a correctness constraint the firmware or the protocol
/// imposes, not a preference:
///
/// * **Empty payload.** Each hop *appends* itself to the `RouteDiscovery` it
///   received, so anything seeded here returns as a hop that was never on the
///   path — and shifts the per-hop SNR list against it.
/// * **Addressed to the node, never broadcast.** The radio's own firmware
///   refuses a multi-hop traceroute aimed at the broadcast address and answers
///   the phone with a warning notification instead of a route, because one
///   such probe would have every node that heard it interrogate every other.
/// * **The node's own channel.** The probe is encrypted with that channel's
///   key; a node sharing only a secondary channel cannot read one sent on the
///   primary. A `channel` that is a hash rather than an index names no slot we
///   can send on (see [isMeshChannelIndex]), so that falls back to primary.
({List<int> payload, int channel, int destination}) traceRouteProbe(
  int nodeNum,
  int? nodeChannel,
) => (
  payload: mesh.RouteDiscovery().writeToBuffer(),
  channel: nodeChannel != null && isMeshChannelIndex(nodeChannel)
      ? nodeChannel
      : 0,
  destination: nodeNum,
);

/// Whether a packet is a traceroute **reply to us** rather than any of the
/// traceroute traffic the mesh carries past this radio.
///
/// The port is shared: a stranger's probe that we relayed, and the answer to
/// it, look exactly like our own. Accepting those resolves whatever probe we
/// have in flight with someone else's path, and the map draws it as ours.
///
/// A reply is told apart by two things — a non-zero `requestId` (only a
/// *response* carries the id of the request it answers; a fresh probe has
/// none) and a destination of this radio.
bool isTraceRouteReply({
  required int? portnum,
  required int requestId,
  required int to,
  required int? myNodeNum,
}) =>
    portnum == MeshPorts.traceroute &&
    requestId != 0 &&
    myNodeNum != null &&
    to == myNodeNum;

/// Decodes a [MeshRoute] from the payload of a `TRACEROUTE_APP` packet.
///
/// A standalone function so the wire decode is testable without a transport:
/// the firmware stamps each hop with the SNR it received the probe at (dB,
/// scaled by 4 on the wire), so a hop's reading is the `snr_towards` entry at
/// its own index — the origin, which sent rather than received, has none, and
/// a list that came up short leaves the missing hops blank rather than
/// misaligned.
///
/// Rebuilds the traced path from a reply's `RouteDiscovery` and the packet
/// header it arrived in.
///
/// **`route` on the wire holds only the hops *between* the two ends.** Each
/// relay appends itself; the destination appends its SNR and returns before
/// writing its id (`appendMyIDandSNR(..., SNRonly: isToUs(&p))`), and the
/// origin never appends at all. So a direct neighbour answers with an *empty*
/// route — a completely successful trace that reads identically to a failure
/// unless the ends are put back, which is what [origin] and [destination] are
/// for. Every official client does the same reconstruction.
///
/// SNR is offset by one against the rebuilt list: `snrTowards[i]` is what
/// `hops[i + 1]` heard the probe at, because the origin received nothing. The
/// firmware pads an unmeasured link with `INT8_MIN`.
MeshRoute decodeMeshRoute(
  List<int> payload, {
  required int origin,
  required int destination,
}) {
  try {
    final discovery = mesh.RouteDiscovery.fromBuffer(payload);
    return MeshRoute(
      target: destination,
      towards: _zipHops([
        origin,
        ...discovery.route,
        destination,
      ], discovery.snrTowards),
      // Absent on firmware that predates the return path — an empty list, not
      // a one-link route the radio never measured.
      back: discovery.routeBack.isEmpty && discovery.snrBack.isEmpty
          ? const []
          : _zipHops([
              destination,
              ...discovery.routeBack,
              origin,
            ], discovery.snrBack),
    );
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'mesh route decode');
    return const MeshRoute.none();
  }
}

/// Firmware's "this link was never measured" pad (`INT8_MIN`).
const int _unknownSnr = -128;

List<MeshRouteHop> _zipHops(List<int> hops, List<int> snrs) {
  return [
    for (var i = 0; i < hops.length; i++)
      MeshRouteHop(
        num: hops[i],
        // The first hop is the sender: it heard nothing, so it has no reading.
        snr: i > 0 && i - 1 < snrs.length && snrs[i - 1] != _unknownSnr
            ? snrs[i - 1] / 4.0
            : null,
      ),
  ];
}
