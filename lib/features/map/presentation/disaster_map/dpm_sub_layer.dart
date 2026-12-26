/// One switchable overlay of the disaster-prevention map: its tile source, its
/// filters, and what is selected on it.
library;

import 'package:material_ui/material_ui.dart';

/// A switchable DPM overlay (aed / restroom / shelter) — its tile source,
/// points layer, visibility, and tap-selection state.
abstract class DpmSubLayerBase {
  DpmSubLayerBase({
    required this.id,
    required this.sourceId,
    required this.pointsLayerId,
    required this.tileLayer,
    required this.color,
    required this.icon,
    this.filters = const {},
  });

  /// Tile-layer / route name (`aed`, `restroom`, `shelter`).
  final String id;

  final String sourceId;
  final String pointsLayerId;

  /// MVT source-layer name inside the tileset (matches [id]).
  final String tileLayer;

  /// Marker colour, as a MapLibre hex paint string.
  final String color;

  /// Leading icon for the overlay menu / legend, and the map marker's glyph.
  final IconData icon;

  /// Visible — on by default.
  final ValueNotifier<bool> visible = ValueNotifier(true);

  /// Filter dimensions keyed by tile property, when the sub-layer is
  /// filterable (restroom `type2` + `type`; shelter `category`; AED none).
  /// A dimension starts with nothing selected (no constraint); checking a
  /// chip narrows what renders to those values.
  final Map<String, DpmFilter> filters;

  final ValueNotifier<int?> selectionId = ValueNotifier<int?>(null);
  final ValueNotifier<int> selectionRevision = ValueNotifier<int>(0);
  final ValueNotifier<String?> previewName = ValueNotifier<String?>(null);
  final ValueNotifier<String?> previewPlace = ValueNotifier<String?>(null);

  /// Typed [detail] slot — set on a successful fetch.
  void setDetail(Object? detail);

  /// Clears selection + preview + detail.
  void clearSelection() {
    selectionId.value = null;
    previewName.value = null;
    previewPlace.value = null;
    setDetail(null);
  }
}

/// One filterable dimension of a DPM sub-layer — the tile property it reads
/// and the values currently allowed to render.
final class DpmFilter {
  DpmFilter(this.property);

  /// Tile property this dimension filters on (`type2` / `type` / `category`).
  final String property;

  /// Values currently allowed to render; empty (the default) = no constraint.
  final ValueNotifier<Set<Object>> values = ValueNotifier(const <Object>{});
}

/// [DpmSubLayerBase] with a typed [detail] notifier for the sheet body.
final class DpmSubLayer<T> extends DpmSubLayerBase {
  DpmSubLayer({
    required super.id,
    required super.sourceId,
    required super.pointsLayerId,
    required super.tileLayer,
    required super.color,
    required super.icon,
    super.filters,
  });

  final ValueNotifier<T?> detail = ValueNotifier<T?>(null);

  @override
  void setDetail(Object? detail) => this.detail.value = detail as T?;
}
