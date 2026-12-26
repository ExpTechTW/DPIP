/// The items on a movement timeline: a stay, a trip, and the entry around each.
library;

/// Rough movement mode inferred locally from average speed — only for picking
/// a familiar timeline icon (walk / cycle / drive), never claiming ground truth.
enum TrackTravelMode { walking, cycling, driving }

/// A geographic bounding box, matching `TrackDigest.bounds`.
typedef TrackBounds = ({double south, double west, double north, double east});

/// A place the device lingered at (or an isolated fix with gaps on both sides).
class TrackStay {
  const TrackStay({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.latitude,
    required this.longitude,
    required this.fixes,
  });

  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final double latitude;
  final double longitude;
  final int fixes;

  Duration get duration => endTime.difference(startTime);
}

/// One continuous movement between two stays (or a standalone outing).
class TrackTrip {
  const TrackTrip({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.distanceKm,
    required this.mode,
    required this.path,
    required this.bounds,
  });

  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final double distanceKm;
  final TrackTravelMode mode;

  /// Downsampled `(latitude, longitude)` polyline for map highlighting.
  final List<(double, double)> path;
  final TrackBounds bounds;

  Duration get duration => endTime.difference(startTime);
}

/// One item on the chronological timeline — either a stay or a trip.
sealed class TrackTimelineEntry {
  const TrackTimelineEntry();

  String get id;
  DateTime get startTime;
  DateTime get endTime;
}

final class TrackStayEntry extends TrackTimelineEntry {
  const TrackStayEntry(this.stay);

  final TrackStay stay;

  @override
  String get id => stay.id;

  @override
  DateTime get startTime => stay.startTime;

  @override
  DateTime get endTime => stay.endTime;
}

final class TrackTripEntry extends TrackTimelineEntry {
  const TrackTripEntry(this.trip);

  final TrackTrip trip;

  @override
  String get id => trip.id;

  @override
  DateTime get startTime => trip.startTime;

  @override
  DateTime get endTime => trip.endTime;
}
