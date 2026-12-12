import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/platform/widget_location_catalog.dart';
import 'package:dpip/core/platform/widget_snapshot_writer.dart';
import 'package:dpip/core/settings/region_store.dart';

final class WidgetLocationCatalogCoordinator {
  WidgetLocationCatalogCoordinator(
    this._regions,
    this._directory,
    this._writer,
  );

  final RegionStore _regions;
  final TownDirectory _directory;
  final WidgetSnapshotWriter _writer;

  List<String>? _lastSavedCodes;
  Future<void> _pendingWrite = Future<void>.value();
  bool _started = false;

  void start() {
    if (_started) return;

    _started = true;
    _regions.addListener(_handleRegionChanged);

    _schedulePublish(force: true);
  }

  void dispose() {
    if (!_started) return;

    _regions.removeListener(_handleRegionChanged);
    _started = false;
  }

  Future<void> waitForPendingWrites() => _pendingWrite;

  void _handleRegionChanged() {
    _schedulePublish();
  }

  void _schedulePublish({bool force = false}) {
    final savedCodes = _regions.savedCodes;

    if (!force && _sameCodes(_lastSavedCodes, savedCodes)) {
      return;
    }

    final scheduled = List<String>.unmodifiable(savedCodes);
    _lastSavedCodes = scheduled;

    final catalog = createWidgetLocationCatalog(
      savedCodes: savedCodes,
      townDirectory: _directory,
    );

    final json = jsonEncode(catalog.toJson());

    _pendingWrite = _pendingWrite.then((_) async {
      // Keep the retry inside the serial queue. An intervening removal
      // must be delivered before a re-add of the same town.
      for (var attempt = 0; attempt < 2; attempt++) {
        final result = await _writer.write(
          kind: WidgetSnapshotKind.locationCatalog,
          json: json,
        );
        if (result.isOk) return;
        final failure = result.failureOrNull;
        if (attempt != 0 ||
            !_started ||
            failure is! WidgetSnapshotFailure ||
            failure.reason != WidgetSnapshotFailureReason.writeFailed) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (!_started) break;
      }
      if (identical(_lastSavedCodes, scheduled)) _lastSavedCodes = null;
    });
  }

  bool _sameCodes(List<String>? previous, List<String> current) {
    if (previous == null || previous.length != current.length) {
      return false;
    }

    for (var index = 0; index < current.length; index++) {
      if (previous[index] != current[index]) {
        return false;
      }
    }

    return true;
  }
}
