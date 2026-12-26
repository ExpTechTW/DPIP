/// The EEW overlay of a seismic monitor: the P/S wave-front radii at an
/// instant and the GeoJSON drawn from them. Shared by the live monitor and the
/// report replay, each on its own clock.
library;

import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/shared/map/geo_circle.dart';
import 'package:dpip/shared/map/wavefront_ring.dart';

/// P and S radii at [now], in metres, one ring per uncancelled alert in
/// order — radii from the CWA travel-time table (the source the legacy app's
/// `calcWaveRadius` used).
///
/// [table] may be null while the bundled asset is still loading: the radii are
/// 0 until it resolves. So are those of a report whose origin is in the future
/// (a clock skew or a just-published event). A cancelled alert has no ring:
/// [eewWavefrontGeoJson] draws nothing for it, so its radius must not keep the
/// upload gate awake.
List<WavefrontRing> eewWavefrontRings(
  List<Eew> alerts,
  SeismicTravelTimeTable? table,
  DateTime now,
) {
  final rings = <WavefrontRing>[];
  for (final eew in alerts) {
    if (eew.isCancelled) continue;
    final info = eew.info;
    var p = 0.0;
    var s = 0.0;
    if (table != null) {
      final elapsed = now.difference(
        DateTime.fromMillisecondsSinceEpoch(info.time, isUtc: true),
      );
      if (!elapsed.isNegative) {
        final radius = table.waveRadius(info.depth, elapsed);
        p = radius.p * 1000;
        s = radius.s * 1000;
      }
    }
    rings.add(
      WavefrontRing(
        id: '${eew.id}:${eew.serial}',
        pMetres: p,
        sMetres: s,
        latitude: info.latitude,
      ),
    );
  }
  return rings;
}

/// The overlay as GeoJSON: per active alert an epicentre cross plus the
/// expanding P/S wave-front rings, from the [rings] [eewWavefrontRings] gave
/// for the same [alerts] — already evaluated, so a 60 Hz upload does not ask
/// the table a second time.
///
/// A ring of radius 0 is left out and its cross still drawn, so a wavefront
/// that hasn't started is never shown. A cancelled alert renders nothing at
/// all: its rings would show a wave the agency has just said is not coming.
Map<String, dynamic> eewWavefrontGeoJson(
  List<Eew> alerts,
  List<WavefrontRing> rings,
) {
  final features = <Map<String, dynamic>>[];
  var ringIdx = 0;
  for (final eew in alerts) {
    if (eew.isCancelled) continue;
    final info = eew.info;
    final ring = rings[ringIdx++];
    if (ring.pMetres > 0) {
      addCircleFeatures(
        features,
        info.latlng,
        ring.pMetres,
        lineProperties: const {'type': 'p-line'},
      );
    }
    if (ring.sMetres > 0) {
      addCircleFeatures(
        features,
        info.latlng,
        ring.sMetres,
        fillProperties: _sWaveProperties('s-fill', eew),
        lineProperties: _sWaveProperties('s-line', eew),
      );
    }
    features.add({
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [info.longitude, info.latitude],
      },
      'properties': {'type': 'x'},
    });
  }
  return {'type': 'FeatureCollection', 'features': features};
}

/// Properties for an S-wave feature. `alert` (1 only for a 警報 — [Eew.isWarning],
/// the `status == 1` split TREM-Lite paints on) is what the S-wave fill and
/// line paint on: 警報 rings red, 預警 rings orange.
Map<String, dynamic> _sWaveProperties(String type, Eew eew) => {
  'type': type,
  'alert': eew.isWarning ? 1 : 0,
};
