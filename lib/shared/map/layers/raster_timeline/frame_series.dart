/// What a raster timeline reads from its list of frame ids: which frames lie
/// near a given one, and the instant an id stands for.
library;

/// The frames within [ringRadius] of [index], with the first and last index they
/// span.
(int, int, Set<String>) frameRingAt(
  List<String> orderedIds,
  int index,
  int ringRadius,
) {
  final low = (index - ringRadius).clamp(0, orderedIds.length - 1);
  final high = (index + ringRadius).clamp(0, orderedIds.length - 1);
  return (low, high, <String>{for (var i = low; i <= high; i++) orderedIds[i]});
}

/// Up to [budget] frames, nearest to [centre] first.
List<String> nearestFrames(
  List<String> orderedIds,
  int centre,
  int budget, {
  int direction = 1,
}) {
  final n = orderedIds.length;
  final limit = budget < n ? budget : n;
  final result = <String>[];
  void add(int i) {
    if (result.length < limit && i >= 0 && i < n) {
      result.add(orderedIds[i]);
    }
  }

  add(centre);
  for (var r = 1; result.length < limit && r < n; r++) {
    // The direction the finger last moved gets each distance's first slot.
    // Under a tight cap this keeps the likely next frame, not the equally
    // distant frame behind the gesture.
    add(centre + r * direction);
    add(centre - r * direction);
  }
  return result;
}

/// Decodes a frame id into its instant.
///
/// Ids are Unix seconds (or milliseconds — both are in use across endpoints);
/// an ISO-8601 string is accepted as a fallback. A versioned id may append
/// `@revision`: the timestamp before it remains the instant while the complete
/// string remains the cache identity. Memoised per complete id.
DateTime parseFrameTime(String id) =>
    _frameTimeCache.putIfAbsent(id, () => _parse(id));

final Map<String, DateTime> _frameTimeCache = {};

DateTime _parse(String id) {
  final separator = id.indexOf('@');
  final timeId = separator < 0 ? id : id.substring(0, separator);
  final epoch = int.tryParse(timeId);
  if (epoch != null) {
    final ms = epoch >= 1000000000000 ? epoch : epoch * 1000;
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }
  return DateTime.tryParse(timeId)?.toLocal() ??
      DateTime.fromMillisecondsSinceEpoch(0);
}
