/// The native style layers of the detailed OSM overlay: a data table.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_layer_groups.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

enum GsiLayerKind { fill, line, symbol }

@immutable
class GsiStyleLayer {
  const GsiStyleLayer({
    required this.id,
    required this.group,
    required this.kind,
    required this.sourceLayer,
    required this.properties,
    this.minZoom,
    this.filter,
  });

  final String id;
  final GsiLayerGroup group;
  final GsiLayerKind kind;
  final String sourceLayer;
  final LayerProperties properties;
  final double? minZoom;
  final dynamic filter;

  LayerProperties propertiesWithVisibility(bool visible) {
    final visibility = visible ? 'visible' : 'none';
    return switch (properties) {
      final FillLayerProperties value => value.copyWith(
        FillLayerProperties(visibility: visibility),
      ),
      final LineLayerProperties value => value.copyWith(
        LineLayerProperties(visibility: visibility),
      ),
      final SymbolLayerProperties value => value.copyWith(
        SymbolLayerProperties(visibility: visibility),
      ),
      _ => throw StateError('Unsupported OSM layer properties for $id'),
    };
  }
}

String _color(String value) => value.vision;

/// The exact source-layer mapping and visual hierarchy from the documented web
/// implementation, with a light palette added for the app's light theme.
List<GsiStyleLayer> gsiStyleLayers(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final halo = _color(dark ? '#212837' : '#F2F3F5');
  final text = _color(dark ? '#E8ECF2' : '#25282E');
  return [
    GsiStyleLayer(
      id: 'gsi-landcover',
      group: GsiLayerGroup.surface,
      kind: GsiLayerKind.fill,
      sourceLayer: 'landcover',
      properties: FillLayerProperties(
        fillColor: [
          'match',
          ['get', 'class'],
          'wood',
          _color(dark ? '#1F3324' : '#CFE3CA'),
          'grass',
          _color(dark ? '#233A26' : '#DBE8C9'),
          _color(dark ? '#212C22' : '#E5E8DD'),
        ],
        fillOpacity: 0.9,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-park',
      group: GsiLayerGroup.parks,
      kind: GsiLayerKind.fill,
      sourceLayer: 'park',
      properties: FillLayerProperties(
        fillColor: _color(dark ? '#274A2E' : '#CFE8D2'),
        fillOpacity: 0.55,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-park-outline',
      group: GsiLayerGroup.parks,
      kind: GsiLayerKind.line,
      sourceLayer: 'park',
      properties: LineLayerProperties(
        lineColor: _color(dark ? '#3F7A4A' : '#79A983'),
        lineWidth: 1,
        lineDasharray: const [2, 2],
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-landuse',
      group: GsiLayerGroup.landUse,
      kind: GsiLayerKind.fill,
      sourceLayer: 'landuse',
      properties: FillLayerProperties(
        fillColor: [
          'match',
          ['get', 'class'],
          'residential',
          _color(dark ? '#242830' : '#E3E1DD'),
          'commercial',
          _color(dark ? '#332226' : '#EADADC'),
          'industrial',
          _color(dark ? '#2A2436' : '#DDD8E8'),
          // Military land remains neutral: red means an alert in DPIP.
          'military',
          _color(dark ? '#2F2B33' : '#D8D4DC'),
          'school',
          _color(dark ? '#332F1F' : '#ECE6CC'),
          'university',
          _color(dark ? '#332F1F' : '#ECE6CC'),
          'cemetery',
          _color(dark ? '#1F2C22' : '#D6E4D7'),
          _color(dark ? '#242830' : '#E3E1DD'),
        ],
        fillOpacity: 0.85,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-aeroway-fill',
      group: GsiLayerGroup.airportAreas,
      kind: GsiLayerKind.fill,
      sourceLayer: 'aeroway',
      filter: const [
        'in',
        ['get', 'class'],
        [
          'literal',
          ['apron', 'aerodrome', 'heliport'],
        ],
      ],
      properties: FillLayerProperties(
        fillColor: _color(dark ? '#2E2C3D' : '#DEDCE8'),
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-aeroway-line',
      group: GsiLayerGroup.airportAreas,
      kind: GsiLayerKind.line,
      sourceLayer: 'aeroway',
      filter: const [
        'in',
        ['get', 'class'],
        [
          'literal',
          ['runway', 'taxiway'],
        ],
      ],
      properties: LineLayerProperties(
        lineColor: _color(dark ? '#5B5578' : '#8F89A7'),
        lineWidth: const [
          'match',
          ['get', 'class'],
          'runway',
          8,
          3,
        ],
      ),
    ),
    const GsiStyleLayer(
      id: 'gsi-water',
      group: GsiLayerGroup.water,
      kind: GsiLayerKind.fill,
      sourceLayer: 'water',
      // Transparent by design: the ExpTech base map supplies the sea colour,
      // avoiding a hard rectangle at the OSM dataset bounds.
      properties: FillLayerProperties(fillColor: 'rgba(0, 0, 0, 0)'),
    ),
    GsiStyleLayer(
      id: 'gsi-waterway',
      group: GsiLayerGroup.rivers,
      kind: GsiLayerKind.line,
      sourceLayer: 'waterway',
      properties: LineLayerProperties(
        lineColor: _color(dark ? '#2F6089' : '#5F96C4'),
        lineWidth: const [
          'match',
          ['get', 'class'],
          'river',
          2.5,
          'stream',
          1.2,
          1,
        ],
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-boundary',
      group: GsiLayerGroup.boundaries,
      kind: GsiLayerKind.line,
      sourceLayer: 'boundary',
      properties: LineLayerProperties(
        lineColor: [
          'step',
          ['get', 'admin_level'],
          _color(dark ? '#C77BC0' : '#8E4E8B'),
          3,
          _color(dark ? '#B579AE' : '#885C84'),
          5,
          _color(dark ? '#8A6A8B' : '#776174'),
          8,
          _color(dark ? '#5F5063' : '#6C626D'),
        ],
        lineWidth: const [
          'step',
          ['get', 'admin_level'],
          2.4,
          5,
          1.4,
          8,
          0.8,
        ],
        lineDasharray: const [3, 2],
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-building',
      group: GsiLayerGroup.buildings,
      kind: GsiLayerKind.fill,
      sourceLayer: 'building',
      minZoom: 13,
      properties: FillLayerProperties(
        fillColor: _color(dark ? '#3A3A3F' : '#D3D0CC'),
        fillOutlineColor: _color(dark ? '#55555C' : '#AAA59F'),
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-transportation-case',
      group: GsiLayerGroup.roads,
      kind: GsiLayerKind.line,
      sourceLayer: 'transportation',
      filter: const [
        '!=',
        ['get', 'class'],
        'ferry',
      ],
      properties: LineLayerProperties(
        lineColor: _color(dark ? '#0C0E14' : '#FFFFFF'),
        lineCap: 'round',
        lineJoin: 'round',
        lineWidth: const [
          'interpolate',
          ['linear'],
          ['zoom'],
          8,
          [
            'match',
            ['get', 'class'],
            'motorway',
            1.2,
            'trunk',
            1,
            'primary',
            0.8,
            0.4,
          ],
          16,
          [
            'match',
            ['get', 'class'],
            'motorway',
            14,
            'trunk',
            11,
            'primary',
            9,
            [
              'match',
              ['get', 'class'],
              'service',
              3,
              'path',
              2,
              6,
            ],
          ],
        ],
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-transportation',
      group: GsiLayerGroup.roads,
      kind: GsiLayerKind.line,
      sourceLayer: 'transportation',
      filter: const [
        '!=',
        ['get', 'class'],
        'ferry',
      ],
      properties: LineLayerProperties(
        lineCap: 'round',
        lineJoin: 'round',
        lineColor: [
          'match',
          ['get', 'class'],
          'motorway',
          _color(dark ? '#E8A33D' : '#D4851F'),
          'trunk',
          _color(dark ? '#D99A4E' : '#C7822D'),
          'primary',
          _color(dark ? '#C99A5F' : '#B88942'),
          'secondary',
          _color(dark ? '#8F7A4F' : '#9A8157'),
          'rail',
          _color(dark ? '#7A7A82' : '#77777D'),
          'service',
          _color(dark ? '#3D3D44' : '#C7C4BE'),
          'path',
          _color(dark ? '#5F5540' : '#A89467'),
          _color(dark ? '#4A4A52' : '#B7B3AD'),
        ],
        lineWidth: const [
          'interpolate',
          ['linear'],
          ['zoom'],
          8,
          [
            'match',
            ['get', 'class'],
            'motorway',
            1,
            'trunk',
            0.8,
            'primary',
            0.6,
            0.3,
          ],
          16,
          [
            'match',
            ['get', 'class'],
            'motorway',
            11,
            'trunk',
            8,
            'primary',
            6.5,
            [
              'match',
              ['get', 'class'],
              'service',
              1.5,
              'path',
              1,
              4,
            ],
          ],
        ],
        // MapLibre Native on iOS accepts a constant dash pattern but aborts
        // inside MLNLineStyleLayer when this property is data-driven. Keep the
        // shared road layer solid; a native Objective-C exception cannot be
        // recovered by Dart's try/catch.
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-transportation-name',
      group: GsiLayerGroup.roadNames,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'transportation_name',
      minZoom: 13,
      properties: SymbolLayerProperties(
        symbolPlacement: 'line',
        textField: _nameExpression,
        textFont: const ['Noto Sans TC Regular'],
        textSize: 11,
        textColor: _color(dark ? '#D9B877' : '#725B25'),
        textHaloColor: halo,
        textHaloWidth: 1.2,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-water-name',
      group: GsiLayerGroup.waterNames,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'water_name',
      properties: SymbolLayerProperties(
        textField: _nameExpression,
        textFont: const ['Noto Sans TC Regular'],
        textSize: 12,
        textLetterSpacing: 0.05,
        textColor: _color(dark ? '#7CB3DE' : '#326D9A'),
        textHaloColor: halo,
        textHaloWidth: 1.2,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-mountain-peak',
      group: GsiLayerGroup.peaks,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'mountain_peak',
      properties: SymbolLayerProperties(
        textField: const [
          'format',
          _nameExpression,
          <String, Object>{},
          '\n',
          <String, Object>{},
          [
            'concat',
            [
              'to-string',
              ['get', 'ele'],
            ],
            'm',
          ],
          {'font-scale': 0.85},
        ],
        textFont: const ['Noto Sans TC Regular'],
        textSize: 12,
        textAnchor: 'top',
        textOffset: const [0, 0.4],
        textJustify: 'center',
        textColor: _color(dark ? '#D99A6C' : '#875332'),
        textHaloColor: halo,
        textHaloWidth: 1.4,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-aerodrome-label',
      group: GsiLayerGroup.airportNames,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'aerodrome_label',
      properties: SymbolLayerProperties(
        textField: _nameExpression,
        textFont: const ['Noto Sans TC Regular'],
        textSize: 13,
        textColor: _color(dark ? '#A89ADB' : '#66539C'),
        textHaloColor: halo,
        textHaloWidth: 1.4,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-place',
      group: GsiLayerGroup.placeNames,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'place',
      properties: SymbolLayerProperties(
        textField: _nameExpression,
        textFont: const ['Noto Sans TC Regular'],
        textSize: const [
          'match',
          ['get', 'class'],
          'country',
          18,
          'city',
          15,
          'town',
          13,
          'village',
          11,
          10,
        ],
        textColor: text,
        textHaloColor: halo,
        textHaloWidth: 1.4,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-poi',
      group: GsiLayerGroup.poi,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'poi',
      minZoom: 14,
      properties: SymbolLayerProperties(
        textField: _nameExpression,
        textFont: const ['Noto Sans TC Regular'],
        textSize: 10,
        textOffset: const [0, 0.6],
        textAnchor: 'top',
        textColor: _color(dark ? '#A9B4C2' : '#555D68'),
        textHaloColor: halo,
        textHaloWidth: 1,
      ),
    ),
    GsiStyleLayer(
      id: 'gsi-housenumber',
      group: GsiLayerGroup.houseNumbers,
      kind: GsiLayerKind.symbol,
      sourceLayer: 'housenumber',
      minZoom: 16,
      properties: SymbolLayerProperties(
        textField: const ['get', 'housenumber'],
        textFont: const ['Noto Sans TC Regular'],
        textSize: 9,
        textColor: _color(dark ? '#9A958A' : '#6F6A5F'),
      ),
    ),
  ];
}

const List<Object> _nameExpression = [
  'coalesce',
  ['get', 'name'],
  ['get', 'name:en'],
  ['get', 'name_int'],
];
