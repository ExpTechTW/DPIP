/// Where the event map frames a card's area.
library;

import 'package:dpip/features/events/presentation/event_map_focus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

void main() {
  test('a polygon frames every position, however it is nested', () {
    final bounds = eventGeoJsonBounds({
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, Object?>{},
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              [
                [120.663, 24.1436],
                [120.663, 24.1664],
                [120.687, 24.1664],
                [120.663, 24.1436],
              ],
            ],
          },
        },
        {
          'type': 'Feature',
          'geometry': {
            'type': 'MultiPolygon',
            'coordinates': [
              [
                [
                  [121.0, 23.5],
                  [121.1, 23.6],
                  [121.0, 23.5],
                ],
              ],
            ],
          },
        },
      ],
    })!;
    expect(bounds.southwest, const LatLng(23.5, 120.663));
    expect(bounds.northeast, const LatLng(24.1664, 121.1));
  });

  test('a polygon with no positions frames nothing', () {
    expect(
      eventGeoJsonBounds({'type': 'FeatureCollection', 'features': []}),
      isNull,
    );
  });

  test('the frame leaves 60% of the span around the area', () {
    final frame = eventAreaFrame(
      LatLngBounds(
        southwest: const LatLng(24, 121),
        northeast: const LatLng(25, 122),
      ),
    );
    expect(frame.southwest.latitude, closeTo(23.4, 1e-9));
    expect(frame.southwest.longitude, closeTo(120.4, 1e-9));
    expect(frame.northeast.latitude, closeTo(25.6, 1e-9));
    expect(frame.northeast.longitude, closeTo(122.6, 1e-9));
  });
}
