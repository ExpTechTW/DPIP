/// The properties of the disaster-prevention map's tile features: the filter
/// expression over them, and what a tapped feature says about itself.
library;

import 'package:dpip/features/map/presentation/disaster_map/dpm_sub_layer.dart';

/// MapLibre filter expression for [sub] from its [DpmSubLayerBase.filters];
/// `null` when the sub-layer isn't filterable (AED).
///
/// Nothing selected = no constraint, so the previous filter (if any) must
/// be replaced by one matching every feature — the impossible value
/// (`type2 = -1` / `category = ''`), negated. Every comparison is
/// **binary** (two operands only): MapLibre's iOS predicate conversion
/// crashes on any expression with more than three elements —
/// `['in', key, v1, v2, ...]` is misparsed as a collator and the value `v2`
/// (an NSNumber) gets a `.count` message it doesn't implement
/// (`doesNotRecognizeSelector` → SIGABRT). Multi-value membership is instead
/// expressed as an `any` of binary `==` / `in` comparisons, and the two
/// restroom dimensions (`type2` × `type`) combine under a binary `all`.
List<Object>? dpmFilterExpression(
  DpmSubLayerBase sub, {
  required bool isShelter,
}) {
  final filters = sub.filters.values.toList();
  if (filters.isEmpty) return null;
  final expressions = <Object>[];
  for (final filter in filters) {
    final active = filter.values.value;
    if (active.isEmpty) continue;
    final key = <Object>['get', filter.property];
    if (isShelter) {
      // `category` is a JSON-array string — membership, not equality.
      expressions.add(<Object>[
        'any',
        for (final value in active) <Object>['in', value, key],
      ]);
    } else {
      expressions.add(<Object>[
        'any',
        for (final value in active) <Object>['==', key, value],
      ]);
    }
  }
  if (expressions.isEmpty) {
    // No chip selected — render everything (see doc above).
    return <Object>[
      '!=',
      <Object>['get', isShelter ? 'category' : 'type2'],
      isShelter ? '' : -1,
    ];
  }
  if (expressions.length == 1) return expressions.single as List<Object>;
  return <Object>['all', ...expressions];
}

/// Internal tile feature id: top-level feature id first (restroom puts no
/// `id` in its properties), falling back to the property map.
int? dpmFeatureId(dynamic feature) {
  if (feature is Map) {
    final topLevel = _asInt(feature['id']);
    if (topLevel != null) return topLevel;
    final p = feature['properties'];
    if (p is Map) return _asInt(p['id']);
  }
  return null;
}

/// Where the point is, for the sheet to show until its detail arrives.
String? dpmPreviewPlace(DpmSubLayerBase sub, Map<String, dynamic> props) {
  if (sub.id == 'aed') return props['place']?.toString();
  if (sub.id == 'restroom') return props['address']?.toString();
  return null;
}

/// The properties of a rendered [feature]; empty when it carries none.
Map<String, dynamic> dpmFeatureProperties(dynamic feature) {
  if (feature is Map) {
    final p = feature['properties'];
    if (p is Map) return Map<String, dynamic>.from(p);
  }
  return const {};
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
