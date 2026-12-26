/// Domain surface for the LoRa mesh (Meshtastic) transport.
///
/// The interface and its models (`mesh_node.dart`, `mesh_packet.dart`,
/// `mesh_radio.dart`) are **package-free**: they deliberately expose none of
/// `meshtastic_flutter` / `flutter_blue_plus` types, so the presentation layer
/// depends only on this folder and the transport can be swapped without
/// touching a widget. The BLE impl lives in `data/meshtastic_client_impl.dart`.
///
/// Connection and messaging are streams (push-style, like every other
/// realtime surface in the app); one-shot operations return [Result] so a
/// failure is explicit. Scanning is a stream whose error events carry
/// transport failures.
library;

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';

abstract class MeshtasticService {
  /// Requests Bluetooth/location permissions and verifies the adapter is on.
  ///
  /// Idempotent — the first scan or connect calls it implicitly, so a page
  /// that only sends can skip it. The OS may show a permission dialog.
  Future<Result<void>> initialize();

  /// Yields nearby Meshtastic radios until [timeout] elapses.
  ///
  /// Errors (permission denied, adapter off) surface as stream errors; the
  /// stream always ends after the timeout even if devices keep arriving.
  Stream<MeshDevice> scanForDevices({Duration timeout});

  /// Connects to a scanned device and downloads its configuration.
  ///
  /// Replaces any existing connection. Configuration can take a few seconds;
  /// watch [connectionStream] for `connecting` → `configuring` → `connected`.
  Future<Result<void>> connect(MeshDevice device);

  /// Connects to a radio by its BLE id without scanning first — how a saved
  /// radio is picked back up after a drop or an app restart.
  ///
  /// The id is only guaranteed meaningful to this app on iOS, so a failure
  /// here is normal and the caller should fall back to [scanForDevices].
  Future<Result<void>> connectToId(String id);

  /// Who currently holds the BLE link to [deviceId].
  ///
  /// A radio speaks its phone protocol to **one** client at a time: two apps
  /// draining the same mailbox steal each other's packets. This is the only
  /// signal either platform gives us about that.
  Future<MeshLinkOwner> linkOwner(String deviceId);

  /// Drops the connection and clears cached nodes.
  Future<Result<void>> disconnect();

  /// Broadcasts [text] on [channel] (0 = the primary channel).
  ///
  /// Fails with a typed failure when not connected or not configured.
  Future<Result<void>> sendText(String text, {int channel = 0});

  /// Connection lifecycle: connecting / configuring / connected / error …
  Stream<MeshConnectionStatus> get connectionStream;

  /// Every node known to the mesh (including the local radio).
  Stream<MeshNode> get nodeStream;

  /// Incoming mesh packets that carry text.
  Stream<MeshMessage> get messageStream;

  /// Every decoded packet the radio delivers, whatever its app port — the
  /// seam the DPIP data plane listens on (see `dpip_mesh_gateway.dart`).
  Stream<MeshDataPacket> get dataStream;

  /// Sends [payload] on [portnum] over [channel] (the counterpart of
  /// [dataStream]) — to the whole mesh, or to [destination] alone.
  ///
  /// [portnum] is a Meshtastic app port; DPIP traffic uses
  /// [MeshPorts.private] and broadcasts (no [destination]), because a warning
  /// is for everyone in range. [destination] addresses one node instead, which
  /// some ports *require*: the firmware refuses a multi-hop
  /// [MeshPorts.traceroute] to the broadcast address outright, since one probe
  /// would make every node that heard it answer every other — see [traceRoute].
  ///
  /// Payloads are capped by the LoRa frame — see [MeshPorts.maxPayloadBytes].
  /// [wantResponse] asks the destination to unicast a reply, which is how
  /// [traceRoute] collects its answer. [wantAck] asks the mesh to retransmit
  /// until the destination confirms.
  ///
  /// Returns the **packet id** it went out with — the only handle on a packet
  /// once it leaves. The radio names it in a refusal ([noticeStream]), and a
  /// reply carries it back, which is how a caller tells its own answer from
  /// someone else's.
  Future<Result<int>> sendData({
    required int portnum,
    required List<int> payload,
    int channel = 0,
    int? destination,
    bool wantAck = false,
    bool wantResponse = false,
  });

  /// Asks the mesh for the path [nodeNum] is reached by, and yields it on
  /// [routeStream] when the destination answers.
  ///
  /// One request + one reply on the air (each re-flooded by the hops it
  /// passes), 30 s of firmware cooldown between attempts, and only nodes on
  /// the same channel key can participate — the cheapest on-demand path
  /// probe the mesh offers.
  ///
  /// Addressed to [nodeNum], never broadcast: the radio's own firmware drops a
  /// multi-hop traceroute aimed at the broadcast address and warns the phone
  /// (`Multi-hop traceroute to broadcast address is not allowed`), because
  /// one such probe would amplify into every node interrogating every other.
  Future<Result<int>> traceRoute(int nodeNum);

  /// Traceroute replies ([MeshPorts.traceroute] packets), decoded.
  Stream<MeshRoute> get routeStream;

  /// The attached radio's own packet counters, as it reports them.
  ///
  /// The cheapest ground truth in the app: the firmware sends `LocalStats`
  /// straight down the BLE link every ~15 minutes and never over the air, so
  /// reading it costs nothing at all. It answers what no other signal can —
  /// how many packets the *modem* actually saw versus how many survived the
  /// link to us, how many were corrupt, how many were duplicates the mesh
  /// already had, and how often this radio relayed for someone else.
  Stream<MeshLocalStats> get localStatsStream;

  /// The last [localStatsStream] value, or null before the first arrives.
  MeshLocalStats? get localStats;

  /// The radio talking back about something we asked it to do — a refusal, a
  /// rate limit, a warning.
  ///
  /// Without this every in-radio rejection is indistinguishable from silence:
  /// the send returns [Ok] (the packet did reach the radio), nothing goes on
  /// the air, and the caller waits out its timeout for an answer that was
  /// never coming. The radio said what was wrong — this is where it is heard.
  Stream<MeshNotice> get noticeStream;

  /// Packet counters for the current session.
  ///
  /// Exists because a healthy mesh link is mostly **silent**: between events
  /// there is nothing on screen to distinguish "connected and listening" from
  /// "the link died ten minutes ago". A rising receive count is the cheapest
  /// honest proof that the radio is still talking to us.
  MeshTraffic get traffic;

  /// [traffic] on every packet in or out — what a heartbeat indicator watches.
  Stream<MeshTraffic> get trafficStream;

  /// Everything the attached radio has told us about itself, or null before
  /// the config download finishes.
  MeshRadioInfo? get radioInfo;

  /// The radio's channel table as last downloaded (empty before that).
  List<MeshChannel> get channels;

  /// The radio's LoRa region code (`TW`, `EU_868`, `UNSET`…), or null before
  /// the config download.
  String? get region;

  /// The attached radio's own node number, or null before the download.
  int? get myNodeNum;

  /// Makes sure a channel matching [spec] exists on the radio, creating it in
  /// a free slot when it doesn't; returns the channel index.
  ///
  /// Never overwrites a channel the user already uses — if every secondary
  /// slot is taken it fails rather than clobbering one.
  Future<Result<int>> ensureChannel(MeshChannelSpec spec);

  /// Sets the LoRa region.
  ///
  /// **Disruptive**: the firmware disables Bluetooth and reboots the radio
  /// when radio parameters change, so the link drops for ~10 s and every
  /// other Meshtastic client of that radio is affected too. Ask first.
  Future<Result<void>> applyRegion(String region);

  /// Sets the radio's clock to [utc], unless it already has a better source.
  ///
  /// The radio stamps every packet it delivers with its own RTC, and DPIP does
  /// not otherwise set it — so a radio that inherited a wrong time from a
  /// mis-set phone or a mesh peer times-stamps the whole conversation and the
  /// whole node table wrongly, and the app ages both against a calibrated
  /// clock. One local admin write fixes the source instead of every consumer.
  ///
  /// Safe to send unconditionally: the firmware ranks its own time sources and
  /// refuses a downgrade, so a GPS-disciplined radio ignores it. Returns
  /// whether the write reached the radio.
  Future<Result<bool>> setRadioTime(DateTime utc);

  /// Whether a radio is connected and configured.
  bool get isConnected;
}

/// Who holds the BLE link to a radio.
enum MeshLinkOwner {
  /// Nobody on this phone — a normal connect.
  free,

  /// This app already has a link (a stale one is dropped before reconnecting).
  thisApp,

  /// Another app on this phone (typically the official Meshtastic client).
  /// Neither platform lets us close it; the user has to.
  otherApp,
}

/// Connection lifecycle of the attached radio.
enum MeshConnectionState {
  /// Not connected to any radio.
  disconnected,

  /// BLE link up, configuration download in progress.
  connecting,

  /// Connected and receiving configuration.
  configuring,

  /// Connected and ready for communication.
  connected,

  /// Connection lost or a fatal error.
  error,
}

/// A radio discovered by [MeshtasticService.scanForDevices].
class MeshDevice {
  const MeshDevice({required this.id, required this.name});

  /// BLE address (`remoteId`), stable across scans — the handle [connect]
  /// uses.
  final String id;

  /// Advertised platform name (empty on some radios).
  final String name;

  @override
  bool operator ==(Object other) => other is MeshDevice && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'MeshDevice($id, $name)';
}

/// Connection status of the attached radio.
class MeshConnectionStatus {
  const MeshConnectionStatus({
    required this.state,
    this.deviceName,
    this.errorMessage,
  });

  final MeshConnectionState state;
  final String? deviceName;
  final String? errorMessage;
}
