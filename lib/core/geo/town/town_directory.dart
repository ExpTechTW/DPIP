import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The Taiwan township directory, loaded from the bundled
/// `assets/location.json.Z`, with lookup by code and by GPS coordinate.
///
/// The centroid-based [nearest] lookup is the **fallback** for GPS→township
/// resolution — used at sea, in a boundary gap, or before the boundary data
/// loads; exact point-in-polygon is [TownBoundaries]. Pure and injectable —
/// [fromJson] builds it from decoded data so the lookup is unit-testable without
/// the asset.
class TownDirectory {
  const TownDirectory(this._byCode);

  final Map<String, Town> _byCode;

  /// Builds the directory from the raw `code → {city,…}` JSON map, injecting the
  /// map key as each town's [Town.code].
  factory TownDirectory.fromJson(Map<String, dynamic> json) => TownDirectory({
    for (final entry in json.entries)
      entry.key: Town.fromJson({
        ...entry.value as Map<String, dynamic>,
        'code': entry.key,
      }),
  });

  /// Loads and decodes the bundled directory in a background isolate
  /// (`gzip` → JSON → [TownDirectory]) so neither JSON decoding nor object
  /// construction stalls startup frames on the UI isolate.
  static Future<TownDirectory> load() async {
    final bytes = await rootBundle.load('assets/location.json.Z');
    final raw = bytes.buffer.asUint8List();
    return Isolate.run(
      () => TownDirectory.fromJson(
        jsonDecode(utf8.decode(gzip.decode(raw))) as Map<String, dynamic>,
      ),
    );
  }

  /// Every township.
  Iterable<Town> get all => _byCode.values;

  /// City display names (`縣市`) in directory order, each listed once — the
  /// first level of the region picker.
  List<String> get cities {
    final seen = <String>{};
    return [
      for (final town in _byCode.values)
        if (seen.add(town.cityName)) town.cityName,
    ];
  }

  /// The townships in [cityName] (matched on [Town.cityName]), in directory
  /// order — the second level of the region picker.
  List<Town> townsInCity(String cityName) => [
    for (final town in _byCode.values)
      if (town.cityName == cityName) town,
  ];

  /// The township with [code], or null.
  Town? byCode(String? code) => code == null ? null : _byCode[code];

  /// The township whose centroid is nearest to ([lat], [lng]), or null when
  /// none is within [_maxDistanceKm]. Distance is cos-weighted planar (fine at
  /// Taiwan's extent) so no per-town trig is needed.
  ///
  /// The range limit is what makes this answer "which Taiwan township is this,
  /// if any" instead of "which of these points is least far away". Without it
  /// distance grew monotonically westward, so every coordinate on the planet
  /// resolved to the westernmost township — Lieyu, Kinmen — and a user in the
  /// Americas had 金門縣 烈嶼鄉 reported as 所在地. The limit sits far beyond
  /// the readings the nearest-centroid fallback exists for (a boat a few tens
  /// of km offshore, a gap in the boundary data) and far short of another
  /// country.
  Town? nearest(double lat, double lng) {
    final cosLat = math.cos(degToRad(lat));
    Town? best;
    var bestSq = double.infinity;
    for (final town in _byCode.values) {
      final dLat = lat - town.lat;
      final dLng = (lng - town.lng) * cosLat;
      final sq = dLat * dLat + dLng * dLng;
      if (sq < bestSq) {
        bestSq = sq;
        best = town;
      }
    }
    return bestSq <= _maxDistanceDegSq ? best : null;
  }

  /// How far from a township centroid a point may be and still be reported as
  /// that township.
  static const double _maxDistanceKm = 100;
  static const double _maxDistanceDeg = _maxDistanceKm / kKmPerDegree;
  static const double _maxDistanceDegSq = _maxDistanceDeg * _maxDistanceDeg;
}
