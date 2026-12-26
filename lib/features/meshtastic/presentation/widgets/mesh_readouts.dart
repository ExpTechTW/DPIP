import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/core/realtime/app_time.dart';

/// How long ago something happened, compact and unit-suffixed.
// l10n-ignore: numeric age readout used in diagnostics rows
String meshSinceLabel(DateTime? at) {
  if (at == null) return '—';
  // The same calibrated clock the stores stamped the sample with — see the
  // node sheet's _relative for why the wall clock is the wrong baseline here.
  return '${meshDurationLabel(AppTime.utc.toLocal().difference(at))} ago';
}

/// How long something lasted, compact and unit-suffixed.
// l10n-ignore: numeric duration readout used in diagnostics rows
String meshDurationLabel(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds}s';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inDays}d ${d.inHours % 24}h';
}

/// Meshtastic app ports, named where the name helps and numbered otherwise.
// l10n-ignore: protocol port names
String meshPortLabel(int portnum) => switch (portnum) {
  1 => 'Text',
  3 => 'Position',
  4 => 'Node info',
  5 => 'Routing',
  6 => 'Admin',
  8 => 'Waypoint',
  10 => 'Detection',
  67 => 'Telemetry',
  70 => 'Traceroute',
  71 => 'Neighbour info',
  MeshPorts.private => 'DPIP',
  _ => 'Port $portnum',
};

/// A byte count in the unit that keeps it short.
// l10n-ignore: byte counter
String meshBytesLabel(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} kB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
