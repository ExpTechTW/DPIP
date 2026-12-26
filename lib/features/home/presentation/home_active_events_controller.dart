/// Loads currently active disaster events for the home sheet (collapsed).
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_event_snapshot.dart';
import 'package:flutter/widgets.dart';

/// Fetches the *active* (realtime) event feed for the home sheet, following the
/// selected [RegionStore] area. Only Nationwide requests the national list.
/// The server determines which warnings also apply to a given township.
///
/// The server only lists cards in force; [events] still drops any card that
/// is not [EventCard.isActiveAt] the calibrated now, so a list fetched before
/// a card ended never shows it as active.
class HomeActiveEventsController extends ChangeNotifier
    with WidgetsBindingObserver {
  HomeActiveEventsController(
    this._repository,
    this._regions, {
    this._locale,
    this._directory,
  }) {
    _regions.addListener(_sync);
    _calibrations = AppTime.calibrations?.listen((_) {
      if (_disposed) return;
      final rechecked = _snapshot.confirmTime(AppTime.utc);
      if (_expiry == null && !rechecked) return;
      final previous = _deadline;
      _scheduleExpiry();
      if (rechecked || _deadline != previous) notifyListeners();
    });
    _locale?.addListener(_languageChanged);
    if (_locale != null) WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  final EventRepository _repository;
  final RegionStore _regions;
  final LocaleController? _locale;
  final TownDirectory? _directory;

  final _snapshot = HomeActiveEventSnapshot(
    awaitingCalibration: !AppTime.isSynced,
  );
  bool _disposed = false;
  Timer? _expiry;
  DateTime? _deadline;
  late final StreamSubscription<void>? _calibrations;
  bool _loading = false;
  Failure? _failure;
  ({String? code, bool nationwide})? _selection;
  int _generation = 0;

  /// Cards in force at [AppTime.utc] for the current area, newest first.
  List<EventCard> get events =>
      _selection == _scope ? _snapshot.events(AppTime.utc) : const [];

  /// Whether a fetch is in flight.
  bool get loading => _loading;

  /// The last failure, if the most recent fetch failed.
  Failure? get failure {
    if (_failure != null || _loading) return _failure;
    // A feed with only device-clock expiries cannot yet confirm all clear.
    if (_snapshot.hasProvisionalExpiry && events.isEmpty) {
      return const UnexpectedFailure('Unconfirmed active event expiry');
    }
    return null;
  }

  /// The township the list is for; null for the nationwide list. A detail
  /// opened from the list asks for this township's text.
  String? get regionCode => _regions.selectedCode;

  /// A missing GPS fix has no feed, including on a manual or resume refresh.
  bool get hasArea => regionCode != null || _regions.selected is NationwideArea;

  ({String? code, bool nationwide}) get _scope =>
      (code: regionCode, nationwide: _regions.selected is NationwideArea);

  void _sync() {
    if (_selection != _scope) unawaited(refresh());
  }

  // The repository resolves the app language at request time. Invalidate the
  // old request on both settings changes and changes to the followed system.
  void _languageChanged() => unawaited(refresh());

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (_locale?.locale == null) _languageChanged();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    final scope = _scope;
    if (_selection != scope) {
      // Loss of GPS and an explicit national selection both have a null
      // code, but only the latter owns a national snapshot.
      _snapshot.clear();
      _selection = scope;
    }
    // The same township can be selected again before its first request ends.
    // Invalidate on every request, including retries and loss of GPS.
    final generation = ++_generation;
    final code = scope.code;
    _failure = null;
    _loading = hasArea;
    // EventRepository treats a malformed code as nationwide. A damaged saved
    // selection must never silently widen Home's warning scope.
    final directory = _directory;
    if (code != null && directory != null && directory.byCode(code) == null) {
      _failure = const DecodeFailure('Unknown township');
      _loading = false;
    }
    _scheduleExpiry();
    notifyListeners();
    if (!_loading || generation != _generation) return;

    Result<List<EventCard>> result;
    try {
      result = await _repository.activeEvents(regionCode: code);
    } catch (error, stack) {
      // The repository normally returns Err. A throwing implementation must
      // not strand an unawaited resume or locale refresh in loading either.
      Log.handle(error, stack, 'Home active events');
      result = const Err(UnexpectedFailure('Active event request failed'));
    }
    if (generation != _generation) return;
    _loading = false;
    result.when(
      ok: (value) {
        _snapshot.replace(value, AppTime.utc);
        if (value is PartialEventCards) {
          _failure = const DecodeFailure('Incomplete active event list');
        }
      },
      err: (failure) => _failure = failure,
    );
    _scheduleExpiry();
    notifyListeners();
  }

  // A hung request or a failed retry may never cause another build. Wake
  // only at the next server deadline, without polling or extending it.
  void _scheduleExpiry() {
    _expiry?.cancel();
    final now = AppTime.utc;
    final next = _snapshot.expire(now);
    _deadline = next;
    _expiry = null;
    if (next != null) {
      _expiry = Timer(next.difference(now), () {
        _scheduleExpiry();
        notifyListeners();
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_calibrations?.cancel());
    _expiry?.cancel();
    _regions.removeListener(_sync);
    _locale?.removeListener(_languageChanged);
    if (_locale != null) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
