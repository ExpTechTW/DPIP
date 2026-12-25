/// One event card on a plain map of its own.
library;

import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/map/map_event_overlay.dart';
import 'package:dpip/shared/map/map_event_sheet.dart';
import 'package:dpip/shared/map/map_scaffold.dart';
import 'package:material_ui/material_ui.dart';

/// The event in [handoff] on the base map and nothing else — no weather
/// overlay, no layer controls — pushed over the shell with a back chip, so the
/// map tab stays exactly where the user left it.
///
/// The same [MapScaffold] as the map tab, given one layer: the event's area
/// and its sheet ([MapEventLayer]), whose content [sheetBody] supplies.
class EventMapPage extends StatefulWidget {
  const EventMapPage({
    super.key,
    required this.handoff,
    required this.sheetBody,
  });

  /// The event shown; whoever pushed the page fills in its area.
  final MapEventHandoff handoff;

  /// The sheet's content — the card's detail, from the events feature.
  final MapEventSheetBuilder sheetBody;

  @override
  State<EventMapPage> createState() => _EventMapPageState();
}

class _EventMapPageState extends State<EventMapPage> {
  // Built once so the layer keeps its MapLibre state across rebuilds.
  late final MapEventLayer _layer = MapEventLayer(
    widget.handoff,
    sheetBody: widget.sheetBody,
  );

  @override
  Widget build(BuildContext context) => MapScaffold(
    layers: [_layer],
    showLayerChrome: false,
    eventHandoff: widget.handoff,
    onBack: () => Navigator.of(context).maybePop(),
  );
}
