import 'dart:math' as math;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/wave_time.dart';

/// Earthquake Early Warning (EEW) shaking and wave-timing estimates.
///
/// Pure functions ported from the original `core/eew.dart`, decoupled from the
/// map package (via [LatLng]) and from global state.
///
/// The arithmetic is algebraically identical to the original but faster:
/// `pow(x, 2)` is replaced by `x * x` (bit-identical for finite values, no
/// `pow` call), repeated sub-expressions are hoisted, and the magnitude-only
/// factors are lifted out of the per-region loop. Two further identities are
/// applied at their own call sites — see [_pgvIntensity] and [waveTime].
/// `test/features/earthquake/domain/eew/eew_estimator_test.dart` pins every output.
abstract final class EewEstimator {
  /// `log10(1.31)`. See [_pgvIntensity].
  static const double _log10Pgv600ToPgv = 0.11727129565576426;

  /// `10^-1.85`, the magnitude-independent half of the near-field `long` term.
  static const double _tenPowMinus1p85 = 0.01412537544622754;

  /// `sqrt(3)`, the S-wave slowness ratio. See [waveTime].
  static const double _sqrt3 = 1.7320508075688772;

  /// `2 / ln(10)` and `2 * 1.607 / ln(10)` for direct log-domain PGA intensity.
  static const double _twoOverLn10 = 2.0 / math.ln10;
  static const double _pgaDistCoeff = 2.0 * 1.607 / math.ln10;
  static const double _lnPgaConst = 0.5050087384444258; // ln(1.657)

  /// Estimated continuous intensity at [point] for an event of moment
  /// magnitude [magW] at [epicenter] and focal [depth] (km), via the PGV
  /// attenuation model.
  static double areaPgv(
    LatLng epicenter,
    LatLng point,
    double depth,
    double magW,
  ) {
    final epicentralKm = epicenter.distanceTo(point) / 1000;
    final tenPowHalfMag = math.pow(10, 0.5 * magW).toDouble();
    return _pgvIntensity(
      hypocentralKm: math.sqrt(depth * depth + epicentralKm * epicentralKm),
      long: tenPowHalfMag * _tenPowMinus1p85 * 0.5,
      nearField: 0.0028 * tenPowHalfMag,
      base:
          2.68 +
          1.72 * (0.58 * magW + 0.0038 * depth - 1.29 + _log10Pgv600ToPgv),
    );
  }

  /// [areaPgv]'s body, with all event-invariant terms and the hypocentral
  /// distance hoisted by the caller.
  ///
  /// The published model computes `pgv600 = 10^e`, scales it by 1.31, and
  /// returns `2.68 + 1.72·log10(pgv)`. Since `log10(1.31·10^e)` is
  /// `e + log10(1.31)`, the exponentiation and the logarithm cancel exactly.
  static double _pgvIntensity({
    required double hypocentralKm,
    required double long,
    required double nearField,
    required double base,
  }) {
    final x = math.max(hypocentralKm - long, 3.0);
    return base - 1.72 * (math.log(x + nearField) / math.ln10 + 0.002 * x);
  }

  /// Hypocentral distance (km) and estimated intensity at the user's location.
  static ({double dist, double i}) locationInfo({
    required double mag,
    required double depth,
    required LatLng epicenter,
    required LatLng user,
  }) => locationInfoAtDistance(
    mag: mag,
    depth: depth,
    epicentralKm: epicenter.distanceTo(user) / 1000,
  );

  /// Same as [locationInfo] when [epicentralKm] has already been measured,
  /// avoiding a duplicate Haversine when the caller also needs epicentral
  /// distance (e.g. for S-wave travel-time lookup).
  static ({double dist, double i}) locationInfoAtDistance({
    required double mag,
    required double depth,
    required double epicentralKm,
  }) {
    final dist = math.sqrt(epicentralKm * epicentralKm + depth * depth);
    // 2·log10(1.657·exp(1.533·mag)·dist^-1.607) + 0.7 reduces algebraically to
    // one log(dist) with zero math.pow calls.
    var intensity =
        _twoOverLn10 * (_lnPgaConst + 1.533 * mag) +
        0.7 -
        _pgaDistCoeff * math.log(dist);
    if (intensity >= 4.5) {
      final tenPowHalfMag = math.pow(10, 0.5 * mag).toDouble();
      intensity = _pgvIntensity(
        hypocentralKm: dist,
        long: tenPowHalfMag * _tenPowMinus1p85 * 0.5,
        nearField: 0.0028 * tenPowHalfMag,
        base:
            2.68 +
            1.72 * (0.58 * mag + 0.0038 * depth - 1.29 + _log10Pgv600ToPgv),
      );
    }
    return (dist: dist, i: intensity);
  }

  /// Per-region estimated intensity for a map of region code → centroid.
  ///
  /// Returns each region's `{dist, i}` and the overall `maxIntensity`. Takes
  /// plain [LatLng] centroids so it stays free of any data-model coupling.
  static ({Map<String, ({double dist, double i})> regions, double maxIntensity})
  areaPga({
    required LatLng epicenter,
    required double depth,
    required double mag,
    required Map<String, LatLng> regionCentroids,
  }) {
    // Depth- and magnitude-dependent factors are constant across all 368 regions.
    final pgaBase = _twoOverLn10 * (_lnPgaConst + 1.533 * mag) + 0.7;
    final depthSquared = depth * depth;
    final tenPowHalfMag = math.pow(10, 0.5 * mag).toDouble();
    final long = tenPowHalfMag * _tenPowMinus1p85 * 0.5;
    final nearField = 0.0028 * tenPowHalfMag;
    final pgvBase =
        2.68 + 1.72 * (0.58 * mag + 0.0038 * depth - 1.29 + _log10Pgv600ToPgv);

    final regions = <String, ({double dist, double i})>{};
    var maxIntensity = 0.0;
    regionCentroids.forEach((code, centroid) {
      final surfaceDistance = epicenter.distanceTo(centroid) / 1000;
      final dist = math.sqrt(surfaceDistance * surfaceDistance + depthSquared);
      var i = pgaBase - _pgaDistCoeff * math.log(dist);
      if (i >= 4.5) {
        // Reuses hypocentral distance and hoisted event constants.
        i = _pgvIntensity(
          hypocentralKm: dist,
          long: long,
          nearField: nearField,
          base: pgvBase,
        );
      }
      if (i > maxIntensity) maxIntensity = i;
      regions[code] = (dist: dist, i: i);
    });
    return (regions: regions, maxIntensity: maxIntensity);
  }

  /// Analytic P/S travel-time estimate (seconds) for epicentral [distance] (km)
  /// and focal [depth] (km), using the layered-velocity ray approximation.
  ///
  /// The S ray is not traced. The model's S-wave gradient is the P gradient
  /// divided by `sqrt(3)` in **both** terms — `g0/sqrt(3)` over
  /// `G/sqrt(3)` — so the ratio that fixes the ray's geometry is the same
  /// number, the circle centre and both ray angles come out identical, and the
  /// S time is the P time times `sqrt(3)`. Tracing it separately cost two
  /// `atan`, two `tan` and a `log` to arrive at that multiplication.
  static WaveTime waveTime(double depth, double distance) {
    final za = depth;
    final xb = distance;
    final zaSquared = za * za;
    final xbSquared = xb * xb;
    final twoXb = 2 * xb;

    final double g0;
    final double bigG;
    if (depth <= 40) {
      g0 = 5.10298;
      bigG = 0.06659;
    } else {
      g0 = 7.804799;
      bigG = 0.004573;
    }

    final gRatio = g0 / bigG;
    final zc = -gRatio;
    final xc = (xbSquared - 2 * gRatio * za - zaSquared) / twoXb;
    var thetaA = math.atan((za - zc) / xc);
    if (thetaA < 0) thetaA += math.pi;
    thetaA = math.pi - thetaA;
    final thetaB = math.atan(-zc / (xb - xc));
    var ptime =
        (1 / bigG) * math.log(math.tan(thetaA / 2) / math.tan(thetaB / 2));
    // Both caps read the *untraced* times, so the S time is derived before the
    // P time is capped.
    var stime = ptime * _sqrt3;

    if (distance / ptime > 7) ptime = distance / 7;
    if (distance / stime > 4) stime = distance / 4;
    return WaveTime(p: ptime, s: stime);
  }
}
