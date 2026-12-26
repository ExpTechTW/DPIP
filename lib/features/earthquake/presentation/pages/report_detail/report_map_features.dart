import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/shared/map/camera/camera_fit.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_icon_renderer.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// The report's epicentre + station bounds, in the map library's coordinate
/// type — computed here (not on the domain model) so the domain layer stays
/// free of a `maplibre_gl` dependency.
LatLngBounds reportBounds(EarthquakeReport report) => boundsFromPoints([
  LatLng(report.latitude, report.longitude),
  for (final area in report.list.values)
    for (final town in area.town.values) LatLng(town.latitude, town.longitude),
])!;

/// Every town marker (sorted low→high intensity, so a hot reading draws on
/// top of a calm one) plus the epicentre cross last — same draw order as
/// the legacy app's `EarthquakeReport.toGeoJson()`.
Map<String, dynamic> reportMarkersGeoJson(
  EarthquakeReport report, {
  required bool dark,
}) {
  final towns = <StationIntensity>[
    for (final area in report.list.values) ...area.town.values,
  ]..sort((a, b) => a.intensity.compareTo(b.intensity));

  final features = <Map<String, dynamic>>[
    for (final town in towns)
      {
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [town.longitude, town.latitude],
        },
        'properties': {
          'icon': IntensityIconRenderer.nameFor(
            Intensity.displayForReport(town.intensity, report.originTimeUtc),
            useDarkSuffix: !dark,
          ),
        },
      },
    {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [report.longitude, report.latitude],
      },
      'properties': {'icon': 'cross'},
    },
  ];
  return {'type': 'FeatureCollection', 'features': features};
}
