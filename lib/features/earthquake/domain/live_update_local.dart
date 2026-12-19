/// The app's own estimate of a Live Update report at the device — the same
/// [estimateLocalShaking] every EEW card uses, so the Live Update's local
/// intensity and countdown agree with what the app itself shows.
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/earthquake/domain/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';

/// [report] estimated at [observer]: the CWA-scale level and the S-wave
/// arrival, from the CWA travel-time [table] (the analytic approximation
/// without one, as [estimateLocalShaking] does). Null when the report has no
/// epicentre, magnitude or depth to estimate from.
LiveUpdateLocalEstimate? liveUpdateLocalEstimate(
  LiveUpdateReport report,
  LatLng observer, {
  SeismicTravelTimeTable? table,
}) {
  final latitude = report.latitude;
  final longitude = report.longitude;
  final magnitude = report.magnitude;
  final depth = report.depthKm;
  if (latitude == null ||
      longitude == null ||
      magnitude == null ||
      depth == null) {
    return null;
  }
  final origin = report.originTime.millisecondsSinceEpoch;
  final estimate = estimateLocalShaking(
    Eew(
      agency: 'live-update',
      id: '',
      serial: report.serial,
      status: 0,
      isFinal: report.isFinal,
      info: EewInfo(
        time: origin,
        longitude: longitude,
        latitude: latitude,
        depth: depth.toDouble(),
        magnitude: magnitude,
        location: report.epicenter ?? '',
        max: report.maxEstimate ?? 0,
      ),
    ),
    observer,
    table: table,
  );
  final travel = estimate.sArrival;
  if (travel == null) return null;
  return (level: estimate.scale, arrival: report.originTime.add(travel));
}
