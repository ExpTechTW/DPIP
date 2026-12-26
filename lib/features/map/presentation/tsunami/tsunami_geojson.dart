/// A tsunami bulletin as map data: the marks to draw, and the wave band of
/// every predicted coast and observed reading.
library;

import 'package:dpip/features/tsunami/domain/tsunami_report.dart';

/// The warning band of every predicted region [report] carries, by the region
/// name the bundled coastline is keyed on.
///
/// Pure so it is unit-testable. A prediction whose colour has no band is left
/// out rather than defaulted — see [TsunamiWaveBand.ofWarningColor]. Two rows
/// for one region keep the **higher** band: a coast is as dangerous as its
/// worst forecast.
Map<String, TsunamiWaveBand> tsunamiAreaBands(TsunamiReport report) {
  final bands = <String, TsunamiWaveBand>{};
  for (final prediction in report.predictions) {
    final band = TsunamiWaveBand.ofWarningColor(prediction.color);
    if (band == null) continue;
    final known = bands[prediction.area];
    if (known == null || band.index > known.index) {
      bands[prediction.area] = band;
    }
  }
  return bands;
}

/// GeoJSON property naming which of the two marks a feature is.
const String tsunamiEpicenterKind = 'epicenter';
const String tsunamiObservationKind = 'observation';

/// The bulletin as map geometry: the source earthquake, plus every observed
/// station that reported a position.
///
/// Pure (no controller, no widgets) so the shape is unit-testable — and so the
/// one row with `null` coordinates is dropped here, in one place, rather than
/// becoming a `LatLng(null, null)` inside the style.
///
/// Each reading carries its band name in `band` (not a colour), so the circle
/// layer colours every dot by the one scale the legend keys, and a height the
/// text would not parse stays unbanded instead of silently defaulting to a
/// claim about the sea.
Map<String, dynamic> tsunamiGeoJson(TsunamiReport report) => {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [
          report.earthquake.longitude,
          report.earthquake.latitude,
        ],
      },
      'properties': {'kind': tsunamiEpicenterKind},
    },
    for (final observation in report.observations)
      if (observation.longitude != null && observation.latitude != null)
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [observation.longitude, observation.latitude],
          },
          'properties': {
            'kind': tsunamiObservationKind,
            if (observedBand(observation) case final band?) 'band': band.name,
            // Name over its reading, the same two-line shape every station
            // label on this map uses (`stationLabelProps`).
            'label': '${observation.name}\n${observation.height}',
          },
        },
  ],
};

/// The wave band an observation's height text reports, or null when it holds no
/// number to place on the scale.
TsunamiWaveBand? observedBand(TsunamiObservation observation) {
  final centimeters = parseObservedCentimeters(observation.height);
  return centimeters == null ? null : TsunamiWaveBand.of(centimeters);
}
