/// The Live Update's local estimate, wired to what it needs: the device's
/// stored position and the CWA travel-time table.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/features/earthquake/data/eew/seismic_travel_time_source.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/live_update/live_update_local.dart';

/// Estimates a Live Update report at the device with the app's own
/// [liveUpdateLocalEstimate] — in Dart, so the travel-time table and the
/// estimate have one implementation, the one every EEW card uses.
///
/// Runs on whichever engine the push arrives on. In the app's own isolate
/// the table is the one the earthquake feature already loaded
/// ([shareTable]); on the background engine a terminated app's push runs
/// on, it is loaded once per isolate and kept, so only the first report of
/// an event pays for it. The position comes from the native stores
/// ([LiveUpdateNotifier.observer]), which every location path writes and a
/// background engine can read.
class EewLiveUpdateEstimator implements LiveUpdateLocalEstimator {
  EewLiveUpdateEstimator({required this._table, required this._observer});

  /// The estimator the push entry point uses, on any engine.
  factory EewLiveUpdateEstimator.shared() => EewLiveUpdateEstimator(
    table: _sharedTable,
    observer: LiveUpdateNotifier().observer,
  );

  final Future<SeismicTravelTimeTable> Function() _table;
  final Future<LatLng?> Function() _observer;

  /// This isolate's table, once something has asked for it.
  static Future<SeismicTravelTimeTable>? _loaded;

  /// Hands this isolate's estimator the table the app already loads, so the
  /// app's own isolate never loads a second copy.
  static void shareTable(Future<SeismicTravelTimeTable> table) {
    _loaded = table;
  }

  static Future<SeismicTravelTimeTable> _sharedTable() =>
      _loaded ??= const SeismicTravelTimeSource().load();

  @override
  Future<LiveUpdateLocalEstimate?> estimate(LiveUpdatePush push) async {
    final observer = await _observer();
    if (observer == null) return null;
    SeismicTravelTimeTable? table;
    try {
      table = await _table();
    } catch (error, stackTrace) {
      // Without the table the estimate falls back to the analytic travel
      // time, as every EEW card does before the table has loaded.
      Log.handle(error, stackTrace, 'live update: travel-time table');
    }
    return liveUpdateLocalEstimate(push.report, observer, table: table);
  }
}
