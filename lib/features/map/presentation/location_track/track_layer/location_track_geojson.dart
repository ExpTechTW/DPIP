/// The movement track as the GeoJSON its layers draw.
library;

import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/geo/track/track_digest.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';

/// How many shades the age ramp is cut into.
///
/// Strokes are grouped into this many features rather than one feature each:
/// a stroke's coordinates are about 40 bytes of GeoJSON, a feature wrapper
/// around them another 80, so grouping cuts the upload to roughly a third.
/// Eight steps of a ramp that already fades by opacity are not visibly
/// different from a continuous one.
const int _shades = 8;

/// The feature collection for [digest] — strokes and lone dots grouped into
/// [_shades] shades of age, stay pins, optional selected entry highlight, and
/// the last position.
///
/// `r` is the recency within the window, 0 for its oldest fix and 1 for its
/// newest; the layer's paint ramps run on it. Relative rather than absolute
/// age, so every window uses the whole ramp: "today" fades across the day and
/// "all" across the years.
Map<String, dynamic> trackGeoJson(
  TrackDigest? digest, {
  TrackTimeline? timeline,
  String? selectedEntryId,
}) {
  final features = <Map<String, dynamic>>[];
  final first = digest?.first;
  final latest = digest?.latest;
  if (digest != null && first != null && latest != null) {
    features.addAll(_shadedTrack(digest, first, latest));
    // Add stay pins when timeline segmentation is available.
    if (timeline != null && timeline.stays.isNotEmpty) {
      features.add(_stayPins(timeline.stays));
    }
    // Highlight the currently selected stay or trip on top of the base track.
    final selected = _selectedEntry(timeline?.byId(selectedEntryId));
    if (selected != null) features.add(selected);
    features.add(_latestFix(latest));
  }
  return {'type': 'FeatureCollection', 'features': features};
}

/// The strokes and the lone dots, one feature of each for every shade of age.
List<Map<String, dynamic>> _shadedTrack(
  TrackDigest digest,
  TrackFix first,
  TrackFix latest,
) {
  final features = <Map<String, dynamic>>[];
  final start = first.time.millisecondsSinceEpoch;
  final span = latest.time.millisecondsSinceEpoch - start;
  int shadeOf(DateTime time) {
    if (span <= 0) return _shades - 1;
    final r = (time.millisecondsSinceEpoch - start) / span;
    return (r * _shades).floor().clamp(0, _shades - 1);
  }

  final lines = List.generate(_shades, (_) => <List<List<double>>>[]);
  for (final segment in digest.segments) {
    lines[shadeOf(segment.time)].add([
      [segment.fromLongitude, segment.fromLatitude],
      [segment.toLongitude, segment.toLatitude],
    ]);
  }
  final dots = List.generate(_shades, (_) => <List<double>>[]);
  for (final dot in digest.dots) {
    dots[shadeOf(dot.time)].add([dot.longitude, dot.latitude]);
  }
  for (var shade = 0; shade < _shades; shade++) {
    // The middle of the shade's band, so the oldest band is not drawn as
    // faint as a single fix at the very start of the window would be.
    final r = (shade + 0.5) / _shades;
    if (lines[shade].isNotEmpty) {
      features.add({
        'type': 'Feature',
        'geometry': {'type': 'MultiLineString', 'coordinates': lines[shade]},
        'properties': {'kind': 'line', 'r': r},
      });
    }
    if (dots[shade].isNotEmpty) {
      features.add({
        'type': 'Feature',
        'geometry': {'type': 'MultiPoint', 'coordinates': dots[shade]},
        'properties': {'kind': 'dot', 'r': r},
      });
    }
  }
  return features;
}

Map<String, dynamic> _stayPins(List<TrackStay> stays) {
  return {
    'type': 'Feature',
    'geometry': {
      'type': 'MultiPoint',
      'coordinates': [
        for (final stay in stays) [stay.longitude, stay.latitude],
      ],
    },
    'properties': {'kind': 'stay', 'r': 1},
  };
}

/// The highlight of a stay or of a trip; null when nothing is selected.
Map<String, dynamic>? _selectedEntry(TrackTimelineEntry? selected) {
  if (selected is TrackStayEntry) {
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [selected.stay.longitude, selected.stay.latitude],
      },
      'properties': {'kind': 'selected-stay', 'r': 1},
    };
  } else if (selected is TrackTripEntry && selected.trip.path.length >= 2) {
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          for (final (lat, lng) in selected.trip.path) [lng, lat],
        ],
      },
      'properties': {'kind': 'selected-trip', 'r': 1},
    };
  }
  return null;
}

Map<String, dynamic> _latestFix(TrackFix latest) {
  return {
    'type': 'Feature',
    'geometry': {
      'type': 'Point',
      'coordinates': [latest.longitude, latest.latitude],
    },
    'properties': {'kind': 'latest', 'r': 1},
  };
}
