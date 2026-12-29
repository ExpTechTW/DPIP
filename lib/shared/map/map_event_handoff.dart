/// Carries an event card onto the map tab.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:maplibre_gl/maplibre_gl.dart';

/// An event card as the map draws it: who it is (for the banner and the way
/// on to its detail), and the area it covers.
///
/// The area is only in the card's detail, so a focus is usually shown twice:
/// first [loading] with no area, the moment the card is tapped, then again
/// with the area once the detail arrives ([MapEventHandoff.resolve]).
@immutable
class MapEventFocus {
  const MapEventFocus({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.regionCode,
    this.townCodes = const [],
    this.polygon,
    this.bounds,
    this.loading = false,
    this.failed = false,
  });

  /// The card id, for the detail route.
  final int id;

  /// The township whose text the detail opens with; null for nationwide.
  final String? regionCode;

  final String title;
  final String subtitle;

  /// The hazard's icon, chosen by the events feature.
  final IconData icon;

  /// The township codes the card covers (the vector tiles' `CODE`).
  final List<int> townCodes;

  /// The GeoJSON `FeatureCollection` the card was sent with. Drawn instead of
  /// [townCodes] when present: it is the warned area itself, the townships
  /// only the ones it touches.
  final Map<String, dynamic>? polygon;

  /// What to frame; null leaves the camera where it is.
  final LatLngBounds? bounds;

  /// Whether the area is still being fetched.
  final bool loading;

  /// Whether fetching the area failed.
  final bool failed;

  /// Whether there is anything to draw.
  bool get hasArea => polygon != null || townCodes.isNotEmpty;

  /// This focus with its area resolved.
  MapEventFocus withArea({
    List<int> townCodes = const [],
    Map<String, dynamic>? polygon,
    LatLngBounds? bounds,
  }) => MapEventFocus(
    id: id,
    title: title,
    subtitle: subtitle,
    icon: icon,
    regionCode: regionCode,
    townCodes: townCodes,
    polygon: polygon,
    bounds: bounds,
  );

  /// This focus with its area given up on.
  MapEventFocus withFailure() => MapEventFocus(
    id: id,
    title: title,
    subtitle: subtitle,
    icon: icon,
    regionCode: regionCode,
    failed: true,
  );
}

/// The event an event map shows — one per page, made by whoever opens it.
/// Unlike [MapCameraHandoff] and [MapStationHandoff] the focus itself is not
/// one-shot: [MapScaffold] keeps drawing it. Only the move to it is, via
/// [takeFraming].
class MapEventHandoff extends ChangeNotifier {
  MapEventFocus? _focus;
  bool _frame = false;
  int _request = 0;

  /// The event on the map, or null.
  MapEventFocus? get focus => _focus;

  /// Shows [focus], replacing any other, and asks the map to move to it.
  ///
  /// Returns the number of this showing, which the answer to it hands back to
  /// [resolve].
  int show(MapEventFocus focus) {
    _focus = focus;
    _frame = true;
    final request = ++_request;
    notifyListeners();
    return request;
  }

  /// Replaces the shown focus with [focus] (its area resolved, or given up on)
  /// — only while [request], from [show], is still the latest showing. Retries
  /// can overlap, and "still loading" is true for all of them: without the
  /// number the first to answer would win over the one asked for last.
  void resolve(MapEventFocus focus, {required int request}) {
    if (request != _request) return;
    show(focus);
  }

  /// Whether the map still owes [focus] a move to its area; true once per
  /// [show].
  bool takeFraming() {
    final frame = _frame;
    _frame = false;
    return frame;
  }
}
