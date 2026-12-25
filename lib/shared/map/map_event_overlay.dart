/// The event map's only layer: a [MapEventFocus]'s area over the base map.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/map/map_event_sheet.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_style.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// The event area: a light wash and a firm outline in [selectedColor], the
/// purple Home already frames a selected township with.
///
/// The card's polygon is drawn when it has one, else its townships off the
/// base style's vector `town` layer, filtered by `CODE`. [render] redraws from
/// [handoff]'s current focus, so the scaffold re-renders it whenever the focus
/// changes (its area arrives after the page opens).
class MapEventLayer with MapLayerDefaults {
  MapEventLayer(this.handoff, {required this.sheetBody});

  final MapEventHandoff handoff;

  /// What the sheet holds (see [MapEventSheet]).
  final MapEventSheetBuilder sheetBody;

  static const String _sourceId = 'event-area-src';
  static const String _fillLayerId = 'event-area-fill';
  static const String _casingLayerId = 'event-area-casing';
  static const String _lineLayerId = 'event-area-line';

  static const Map<String, dynamic> _empty = {
    'type': 'FeatureCollection',
    'features': <Object>[],
  };

  bool _sourceOnMap = false;

  @override
  String get id => 'event-area';

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).eventDetailTitle;

  @override
  IconData get icon => Icons.place_outlined;

  @override
  bool get usesTimeline => false;

  @override
  double get bottomChromeFraction => MapEventSheet.peekExtent;

  @override
  Widget buildSheet(BuildContext context) =>
      MapEventSheet(handoff: handoff, body: sheetBody);

  @override
  void onStyleReset() => _sourceOnMap = false;

  @override
  Future<void> clear(MapLibreMapController controller) async {
    for (final id in [_lineLayerId, _casingLayerId, _fillLayerId]) {
      try {
        await controller.removeLayer(id);
      } catch (_) {
        // Not on the map — a fresh style, or nothing was shown.
      }
    }
  }

  @override
  Future<void> render(MapLibreMapController controller) async {
    await clear(controller);
    final focus = handoff.focus;
    if (focus == null || !focus.hasArea) return;

    final polygon = focus.polygon;
    final String sourceId;
    String? sourceLayer;
    List<Object>? filter;
    if (polygon != null) {
      if (_sourceOnMap) {
        await controller.setGeoJsonSource(_sourceId, polygon);
      } else {
        await controller.addGeoJsonSource(_sourceId, polygon);
        _sourceOnMap = true;
      }
      sourceId = _sourceId;
    } else {
      if (_sourceOnMap) await controller.setGeoJsonSource(_sourceId, _empty);
      sourceId = 'exptech';
      sourceLayer = 'town';
      filter = [
        'in',
        ['get', 'CODE'],
        ['literal', focus.townCodes],
      ];
    }

    // Under the township names, like every other overlay: a place name inside
    // the area must stay legible.
    final color = selectedColor;
    await controller.addFillLayer(
      sourceId,
      _fillLayerId,
      FillLayerProperties(fillColor: color, fillOpacity: 0.18),
      sourceLayer: sourceLayer,
      filter: filter,
      belowLayerId: townLabelLayerId,
      enableInteraction: false,
    );
    // A dark casing under the purple, the same way [AdminOutline] keeps a
    // border legible over any base.
    await controller.addLineLayer(
      sourceId,
      _casingLayerId,
      const LineLayerProperties(
        lineColor: '#000000',
        lineWidth: 4.5,
        lineOpacity: 0.35,
        lineJoin: 'round',
      ),
      sourceLayer: sourceLayer,
      filter: filter,
      belowLayerId: townLabelLayerId,
      enableInteraction: false,
    );
    await controller.addLineLayer(
      sourceId,
      _lineLayerId,
      LineLayerProperties(lineColor: color, lineWidth: 2.5, lineJoin: 'round'),
      sourceLayer: sourceLayer,
      filter: filter,
      belowLayerId: townLabelLayerId,
      enableInteraction: false,
    );
  }
}
