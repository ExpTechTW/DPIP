/// The event map's bottom sheet.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/widgets/sheet_extent.dart';
import 'package:material_ui/material_ui.dart';

/// Builds what the event sheet holds under its grip for the current [focus].
/// What an event card's detail looks like belongs to the events feature, which
/// this layer may not import, so the app layer hands it in.
typedef MapEventSheetBuilder = Widget Function(
  BuildContext context,
  MapEventFocus focus,
);

/// The event on the map, on the same peek / rest / full sheet as the station,
/// DPM and tsunami layers: at rest the top of [body] (the card's heading), and
/// dragged up the rest of it.
class MapEventSheet extends StatefulWidget {
  const MapEventSheet({super.key, required this.handoff, required this.body});

  final MapEventHandoff handoff;
  final MapEventSheetBuilder body;

  /// Collapsed peek height — also what the scaffold frames the area above.
  static const double peekExtent = 0.24;
  static const double _rest = 0.55;
  static const double _expanded = 1;

  @override
  State<MapEventSheet> createState() => _MapEventSheetState();
}

class _MapEventSheetState extends State<MapEventSheet> {
  final ValueNotifier<double> _extent = ValueNotifier(MapEventSheet.peekExtent);

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExtentSheetChrome(
    extent: _extent,
    keyValue: 'event',
    initial: MapEventSheet.peekExtent,
    min: MapEventSheet.peekExtent,
    max: MapEventSheet._expanded,
    snapSizes: const [MapEventSheet._rest],
    // The body is built once per sheet mount, so it follows the hand-off
    // itself: the area arrives after the page opens.
    content: (context, scrollController) => ListenableBuilder(
      listenable: widget.handoff,
      builder: (context, _) {
        final focus = widget.handoff.focus;
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
          ),
          children: [
            SheetGrip(extent: _extent),
            if (focus != null) widget.body(context, focus),
          ],
        );
      },
    ),
  );
}
