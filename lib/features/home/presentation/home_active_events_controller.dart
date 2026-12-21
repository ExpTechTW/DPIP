/// Loads currently active disaster events for the home sheet (collapsed).
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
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
    _locale?.addListener(_languageChanged);
    if (_locale != null) WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  final EventRepository _repository;
  final RegionStore _regions;
  final LocaleController? _locale;
  final TownDirectory? _directory;

  List<EventCard> _events = const [];
  bool _loading = false;
  Failure? _failure;
  ({String? code, bool nationwide})? _selection;
  int _generation = 0;

  /// Cards in force at [AppTime.utc] for the current area, newest first.
  List<EventCard> get events {
    final now = AppTime.utc;
    return [
      for (final card in _events)
        if (card.kind != EventReportKind.cancel && card.isActiveAt(now)) card,
    ];
  }

  /// Whether a fetch is in flight.
  bool get loading => _loading;

  /// The last failure, if the most recent fetch failed.
  Failure? get failure => _failure;

  /// The township the list is for; null for the nationwide list. A detail
  /// opened from the list asks for this township's text.
  String? get regionCode => _regions.selectedCode;

  /// A missing GPS fix has no feed, including on a manual or resume refresh.
  bool get hasArea => regionCode != null || _regions.selected is NationwideArea;

  void _sync() {
    final selection = (
      code: regionCode,
      nationwide: _regions.selected is NationwideArea,
    );
    if (_selection == selection) return;
    _selection = selection;
    unawaited(refresh());
  }

  // The repository resolves the app language at request time. Invalidate the
  // old request on both settings changes and changes to the followed system.
  void _languageChanged() => unawaited(refresh());

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (_locale?.locale == null) _languageChanged();
  }

  Future<void> refresh() async {
    // The same township can be selected again before its first request ends.
    // Invalidate on every request, including retries and loss of GPS.
    final generation = ++_generation;
    final code = regionCode;
    _events = const [];
    _failure = null;
    _loading = hasArea;
    // EventRepository treats a malformed code as nationwide. A damaged saved
    // selection must never silently widen Home's warning scope.
    final directory = _directory;
    if (code != null && directory != null && directory.byCode(code) == null) {
      _failure = const DecodeFailure('Unknown township');
      _loading = false;
    }
    notifyListeners();
    if (!_loading || generation != _generation) return;

    final result = await _repository.activeEvents(regionCode: code);
    if (generation != _generation) return;
    _loading = false;
    result.when(
      ok: (value) {
        _events = _newestFirst(value);
        if (value is PartialEventCards) {
          _failure = const DecodeFailure('Incomplete active event list');
        }
      },
      err: (failure) => _failure = failure,
    );
    notifyListeners();
  }

  /// [cards] (the server's ascending-id order) by send time, newest first;
  /// cards sent at the same instant keep the newer card first.
  static List<EventCard> _newestFirst(List<EventCard> cards) {
    final sorted = [...cards];
    sorted.sort((a, b) {
      final bySend = b.send.compareTo(a.send);
      return bySend != 0 ? bySend : b.id.compareTo(a.id);
    });
    return sorted;
  }

  @override
  void dispose() {
    _generation++;
    _regions.removeListener(_sync);
    _locale?.removeListener(_languageChanged);
    if (_locale != null) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
