/// Access to CWA tsunami bulletins.
library;

import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';

/// Reads the tsunami index (the event's reports) and one full bulletin.
abstract interface class TsunamiRepository {
  /// All events' reports, newest first; `Ok([])` when CWA has issued nothing.
  /// The map groups these by event number for current and historical browsing.
  Future<Result<List<TsunamiBulletin>>> bulletins();

  /// One report in full, by its [TsunamiBulletin.id].
  Future<Result<TsunamiReport>> report(String id);
}
