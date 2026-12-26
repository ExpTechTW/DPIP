/// The mesh nodes as the GeoJSON the layer uploads, and the signature that says
/// whether an upload would change anything.
library;

import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:flutter/widgets.dart';

/// Everything [meshNodeGeoJson] puts in a feature, in the same node order. Equal
/// signatures are equal collections: the label is a pure function of the
/// name, battery, SNR and hop count, and the dot of online / mqtt / direct
/// / selection.
String meshNodeSignature(MeshNodeStore store, {required int? selected}) {
  final signature = StringBuffer();
  for (final node in store.positioned) {
    signature
      ..write(node.num)
      ..write('|')
      ..write(node.longitude)
      ..write('|')
      ..write(node.latitude)
      ..write('|')
      ..write(node.displayName)
      ..write('|')
      ..write(node.batteryLevel)
      ..write('|')
      ..write(node.snr)
      ..write('|')
      ..write(node.hopsAway)
      ..write('|')
      ..write(store.isOnline(node) ? 1 : 0)
      ..write('|')
      ..write(node.viaMqtt ? 1 : 0)
      ..write('|')
      ..write(node.num == selected ? 1 : 0)
      ..write(';');
  }
  return signature.toString();
}

/// The feature collection of every node with a position; the [selected] one is
/// marked, so that the paint can ring it.
Map<String, dynamic> meshNodeGeoJson(
  MeshNodeStore store, {
  required int? selected,
}) {
  final features = <Map<String, dynamic>>[];
  for (final node in store.positioned) {
    // Bound once: `_twoLineLabel` starts from the same stub, and walking a
    // CJK name's grapheme clusters twice per node per push is the most
    // expensive thing in this loop.
    final name = _shortLabel(node);
    features.add({
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [node.longitude, node.latitude],
      },
      'properties': {
        'num': node.num,
        'name': name,
        // Precomposed rather than concatenated in the style: an empty
        // detail would otherwise leave a trailing blank line under the
        // name.
        'label': _twoLineLabel(node, name),
        'online': store.isOnline(node) ? 1 : 0,
        'mqtt': node.viaMqtt ? 1 : 0,
        // Direct neighbour — a node this radio hears itself, rather than
        // through someone. Binary on purpose: at a 4.5–9 px dot, three
        // grades of ring are indistinguishable, and the meaningful line is
        // between "I can hear this" and "someone relays it for me".
        // Unknown reads the same as not-direct, because that is the
        // conservative claim.
        'direct': node.hopsAway == 0 ? 1 : 0,
        'selected': node.num == selected ? 1 : 0,
      },
    });
  }
  return {'type': 'FeatureCollection', 'features': features};
}

/// Node names run long (`故宮南院 東側山線 (Heltec V3)`); the map shows a
/// readable stub and the mesh page has the full list.
String _shortLabel(MeshNode node) {
  final name = node.displayName.trim();
  if (name.isEmpty) return '0x${node.num.toRadixString(16)}';
  final chars = name.characters;
  return chars.length <= 12 ? name : '${chars.take(12)}…';
}

/// Name over its readings, for the close-in zooms.
///
/// Deliberately **no "heard N minutes ago"** here. This string is baked into
/// the map source and only rewritten when the store changes — so for a node
/// that has gone quiet, which is exactly the node whose age matters, the
/// label would freeze at whatever it said when the node last reported and
/// then keep claiming it. A frozen age is worse than none: the dot's colour
/// already separates heard-recently from silent, and the sheet carries a
/// live "last heard" because it rebuilds.
// l10n-ignore: numeric readouts
String _twoLineLabel(MeshNode node, String name) {
  final parts = <String>[
    if (node.batteryLevel != null)
      node.batteryLevel! > 100 ? 'DC' : '${node.batteryLevel}%',
    if (node.snr != 0) 'SNR ${node.snr.toStringAsFixed(1)}',
    // How far, when the radio knows. Written as text rather than encoded in
    // the dot because it is a small integer with an "unknown" state, and an
    // absent word is the only honest way to draw not-knowing — a shade or a
    // size always looks like a value.
    if (node.hopsAway != null)
      node.hopsAway == 0 ? '0 hop' : '${node.hopsAway} hop',
  ];
  return parts.isEmpty ? name : '$name\n${parts.join(' · ')}';
}
