import 'dart:typed_data';

/// The static RTS detection "box" grid: coarse cells covering Taiwan, each
/// keyed by an integer id. A box lights up when an alerting station stands in
/// it (see `rts_alert_areas.dart`), and the grid turns the lit ids into map
/// polygons. Pure domain data — the grid itself is loaded by the data layer
/// and injected here.
class RtsBoxGrid {
  const RtsBoxGrid(this.rings);

  /// Each box's closed polygon ring (`[lon, lat]` pairs), keyed by its id.
  final Map<int, List<List<double>>> rings;

  /// Lazily cached per-ring AABBs `[minLon, minLat, maxLon, maxLat]` keyed by
  /// ring list identity so `boxAt` rejects ~99% of cells without ray-casting.
  static final Expando<Float64List> _aabbCache = Expando<Float64List>();

  static Float64List _aabbOf(List<List<double>> ring) {
    final cached = _aabbCache[ring];
    if (cached != null) return cached;
    var minLon = double.infinity, minLat = double.infinity;
    var maxLon = -double.infinity, maxLat = -double.infinity;
    for (final pt in ring) {
      final lon = pt[0], lat = pt[1];
      if (lon < minLon) minLon = lon;
      if (lon > maxLon) maxLon = lon;
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
    }
    final box = Float64List.fromList([minLon, minLat, maxLon, maxLat]);
    _aabbCache[ring] = box;
    return box;
  }

  /// The box the point stands in, or null outside every box.
  ///
  /// An even–odd ray cast on each ring — the test the server ran when it still
  /// sent `box` itself, and the one TREM-Lite runs now. The cells tile without
  /// overlapping, so the first hit is the only one.
  int? boxAt(double latitude, double longitude) {
    for (final entry in rings.entries) {
      final ring = entry.value;
      if (ring.isEmpty) continue;
      final aabb = _aabbOf(ring);
      if (longitude < aabb[0] ||
          longitude > aabb[2] ||
          latitude < aabb[1] ||
          latitude > aabb[3]) {
        continue;
      }
      if (_contains(ring, latitude, longitude)) return entry.key;
    }
    return null;
  }

  static bool _contains(
    List<List<double>> ring,
    double latitude,
    double longitude,
  ) {
    var inside = false;
    var xj = ring.last[0];
    var yj = ring.last[1];
    var yjAbove = yj > latitude;
    for (var i = 0; i < ring.length; i++) {
      final pt = ring[i];
      final xi = pt[0];
      final yi = pt[1];
      final yiAbove = yi > latitude;
      if (yiAbove != yjAbove &&
          longitude < (xj - xi) * (latitude - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
      xj = xi;
      yj = yi;
      yjAbove = yiAbove;
    }
    return inside;
  }
}
