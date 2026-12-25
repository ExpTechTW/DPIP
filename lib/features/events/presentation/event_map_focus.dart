/// Opening an event card on its own map.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/events/presentation/event_hazard_style.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// What [AppRoutes.eventMap] is pushed with: the map's hand-off, and the one
/// detail request that both draws the area and fills the sheet.
class EventMapRequest {
  const EventMapRequest({
    required this.handoff,
    required this.detail,
    this.regionCode,
  });

  final MapEventHandoff handoff;

  /// The card's detail with [regionCode]'s text.
  final Future<Result<EventCardDetail>> detail;

  final String? regionCode;

  /// The card id.
  int get id => handoff.focus!.id;
}

/// Opens [card] on its own map ([AppRoutes.eventMap]).
///
/// The list card carries no area, so the map opens at once with the sheet
/// loading, and the area and the detail (with [regionCode]'s text) follow
/// from one request.
void openEventOnMap(
  BuildContext context,
  EventCard card, {
  String? regionCode,
}) {
  final handoff = MapEventHandoff();
  final repository = context.read<EventRepository>();
  final boundaries = context.read<Future<TownBoundaries>>();
  final focus = MapEventFocus(
    id: card.id,
    regionCode: regionCode,
    title: card.title,
    subtitle: card.subtitle,
    icon: card.hazard.icon,
    loading: true,
  );
  handoff.show(focus);
  final detail = repository.detail(id: card.id, regionCode: regionCode);
  unawaited(
    context.pushNamed(
      AppRoutes.eventMap,
      pathParameters: {'id': '${card.id}'},
      queryParameters: {'region': ?regionCode},
      extra: EventMapRequest(
        handoff: handoff,
        detail: detail,
        regionCode: regionCode,
      ),
    ),
  );
  unawaited(_resolveArea(handoff, detail, boundaries, focus));
}

Future<void> _resolveArea(
  MapEventHandoff handoff,
  Future<Result<EventCardDetail>> request,
  Future<TownBoundaries> boundaries,
  MapEventFocus focus,
) async {
  final result = await request;
  final detail = result.valueOrNull;
  if (detail == null) {
    Log.warning(
      'Event ${focus.id} on map: detail failed '
      '(${result.failureOrNull?.message})',
    );
    handoff.resolve(focus.withFailure());
    return;
  }
  // A cancellation can come without an area; the newest report that has one
  // is still where the card was.
  final report = detail.reports.reversed.firstWhere(
    (report) => report.polygon != null || report.area.isNotEmpty,
    orElse: () => detail.latest,
  );
  final polygon = report.polygon;
  final bounds = polygon != null
      ? _geoJsonBounds(polygon)
      : _townBounds(await boundaries, report.area);
  handoff.resolve(
    focus.withArea(
      townCodes: report.area,
      polygon: polygon,
      bounds: bounds == null ? null : eventAreaFrame(bounds),
    ),
  );
}

/// Asks for [request]'s detail again after it failed, and redraws the area
/// from the new answer — the map goes back to loading meanwhile.
Future<Result<EventCardDetail>> retryEventDetail(
  BuildContext context,
  EventMapRequest request,
) {
  final shown = request.handoff.focus!;
  final focus = MapEventFocus(
    id: shown.id,
    regionCode: shown.regionCode,
    title: shown.title,
    subtitle: shown.subtitle,
    icon: shown.icon,
    loading: true,
  );
  request.handoff.show(focus);
  final detail = context.read<EventRepository>().detail(
    id: shown.id,
    regionCode: request.regionCode,
  );
  unawaited(
    _resolveArea(
      request.handoff,
      detail,
      context.read<Future<TownBoundaries>>(),
      focus,
    ),
  );
  return detail;
}

/// [area] with room around it — 60% of its span on every side — so the map
/// shows where it is (the towns and coast around it), not only its outline
/// edge to edge.
@visibleForTesting
LatLngBounds eventAreaFrame(LatLngBounds area) {
  final dLat = (area.northeast.latitude - area.southwest.latitude) * 0.6;
  final dLng = (area.northeast.longitude - area.southwest.longitude) * 0.6;
  return LatLngBounds(
    southwest: LatLng(
      area.southwest.latitude - dLat,
      area.southwest.longitude - dLng,
    ),
    northeast: LatLng(
      area.northeast.latitude + dLat,
      area.northeast.longitude + dLng,
    ),
  );
}

/// The box around every township in [codes] the bundled boundaries know.
LatLngBounds? _townBounds(TownBoundaries boundaries, List<int> codes) {
  final box = _Box();
  for (final code in codes) {
    final bounds = boundaries.boundsFor('$code');
    if (bounds == null) continue;
    box
      ..add(bounds[0], bounds[1])
      ..add(bounds[2], bounds[3]);
  }
  return box.bounds;
}

/// The box around every position in a GeoJSON object, whatever its nesting —
/// a `FeatureCollection`, a `Feature` or a bare geometry.
@visibleForTesting
LatLngBounds? eventGeoJsonBounds(Map<String, dynamic> geoJson) =>
    _geoJsonBounds(geoJson);

LatLngBounds? _geoJsonBounds(Map<String, dynamic> geoJson) {
  final box = _Box();
  void visit(Object? node) {
    switch (node) {
      case {'features': final List<Object?> features}:
        features.forEach(visit);
      case {'geometry': final Object? geometry}:
        visit(geometry);
      case {'geometries': final List<Object?> geometries}:
        geometries.forEach(visit);
      case {'coordinates': final Object? coordinates}:
        visit(coordinates);
      case [final num lng, final num lat, ...]:
        box.add(lng.toDouble(), lat.toDouble());
      case final List<Object?> list:
        list.forEach(visit);
    }
  }

  visit(geoJson);
  return box.bounds;
}

class _Box {
  double _minLng = double.infinity;
  double _minLat = double.infinity;
  double _maxLng = double.negativeInfinity;
  double _maxLat = double.negativeInfinity;

  void add(double lng, double lat) {
    if (!lng.isFinite || !lat.isFinite) return;
    _minLng = math.min(_minLng, lng);
    _minLat = math.min(_minLat, lat);
    _maxLng = math.max(_maxLng, lng);
    _maxLat = math.max(_maxLat, lat);
  }

  LatLngBounds? get bounds => _minLng.isFinite
      ? LatLngBounds(
          southwest: LatLng(_minLat, _minLng),
          northeast: LatLng(_maxLat, _maxLng),
        )
      : null;
}
