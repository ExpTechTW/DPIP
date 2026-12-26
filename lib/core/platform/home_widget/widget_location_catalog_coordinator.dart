import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/platform/home_widget/widget_location_catalog.dart';
import 'package:dpip/core/platform/home_widget/widget_snapshot_writer.dart';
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
  Set<String>? _undelivered;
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

  Future<void> waitForPendingWrites() async {
    // The queue must keep running after failure. Home still needs to know
    // whether the saved target was admitted before it reserves an order.
    // A new explicit refresh can recover without another RegionStore change.
    if (_started && _lastSavedCodes == null && _undelivered != null) {
      _schedulePublish();
    }
    Future<void> pending;
    do {
      pending = _pendingWrite;
      await pending;
    } while (!identical(pending, _pendingWrite));
    if (_undelivered != null) throw StateError('Widget catalog not delivered');
  }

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

    _pendingWrite = _pendingWrite.then((_) async {
      // Preserve all removals across a burst of failed writes, with one
      // bounded set instead of retaining a queue of obsolete catalogs.
      final pending = _undelivered;
      if (pending != null) {
        pending.retainAll(scheduled);
        if (pending.length != scheduled.length &&
            !await _write(pending.toList())) {
          if (identical(_lastSavedCodes, scheduled)) _lastSavedCodes = null;
          return;
        }
      }
      if (await _write(scheduled)) {
        _undelivered = null;
      } else {
        _undelivered = scheduled.toSet();
        if (identical(_lastSavedCodes, scheduled)) _lastSavedCodes = null;
      }
    });
  }

  Future<bool> _write(List<String> codes) async {
    final catalog = createWidgetLocationCatalog(
      savedCodes: codes,
      townDirectory: _directory,
    );
    final json = jsonEncode(catalog.toJson());
    for (var attempt = 0; attempt < 2; attempt++) {
      final result = await _writer.write(
        kind: WidgetSnapshotKind.locationCatalog,
        json: json,
      );
      if (result.isOk) return true;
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
    return false;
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
