import 'package:dpip/features/events/domain/event_card.dart';

// An unreadable open report can have neither text nor a deadline, but its
// translation can still arrive. Only an ended version must stay retired.
typedef _Notice = ({
  EventCard? card,
  EventRevision revision,
  DateTime? end,
  bool ended,
});

extension on EventRevision {
  int compare(EventRevision other) {
    final order = serial.compareTo(other.serial);
    return order != 0 ? order : send.compareTo(other.send);
  }
}

/// The current Home selection only. A complete list replaces everything.
/// Incomplete lists can update individual cards, but omission means nothing.
final class HomeActiveEventSnapshot {
  HomeActiveEventSnapshot({bool awaitingCalibration = false})
    : _provisional = awaitingCalibration ? <int, EventRevision>{} : null;

  // Until the first successful time sync a fast device clock can hide a
  // still-valid warning. Keep the affected IDs in the same bounded snapshot.
  // Only that first calibration can undo a provisional expiry.
  Map<int, EventRevision>? _provisional;
  bool get hasProvisionalExpiry => _provisional?.isNotEmpty ?? false;

  bool confirmTime(DateTime now) {
    final recheck = hasProvisionalExpiry;
    _provisional = null;
    if (recheck) {
      _sorted = null;
      _prune(now);
    }
    return recheck;
  }

  // Null entry = final withdrawal. Null card = ended or unreadable report:
  // remember its version, never its text, until the next complete response.
  final _reports = <int, _Notice?>{};

  // Bound a pathological stream of disjoint partial responses. At capacity
  // continue processing every known ID (especially withdrawals), never evict
  // a warning or forget a cancellation to fit another ID. The section stays
  // in failure/retry. This limit never truncates a complete response.
  static const _partialLimit = 1024;

  List<EventCard>? _sorted;
  DateTime? _next;

  void clear() {
    _reports.clear();
    _provisional?.clear();
    _sorted = null;
    _next = null;
  }

  bool _knownOrFits(int id) =>
      _reports.length < _partialLimit || _reports.containsKey(id);

  void replace(List<EventCard> cards, DateTime now) {
    if (cards is! PartialEventCards) clear();
    _sorted = null;
    for (final card in cards) {
      final id = card.id;
      if (cards is PartialEventCards && !_knownOrFits(id)) continue;
      if (card.kind == EventReportKind.cancel) {
        _provisional?.remove(id);
        _reports[id] = null;
        continue;
      }
      final revision = (serial: card.serial, send: card.send);
      final old = _reports[id];
      if (old == null && _reports.containsKey(id)) continue;
      final order = old == null ? 1 : revision.compare(old.revision);
      if (order < 0) continue;
      // Permit translations of the same report, without extending its
      // deadline or reopening an ended report after a clock correction.
      if (order == 0 && (old?.ended ?? false)) continue;
      final current = order == 0 ? card.withDeadline(old?.end) : card;
      // A zero lifetime is final. Let _prune decide dated expiries so the
      // initial response and the deadline timer follow the same clock rules.
      final hasLifetime = current.expiresOpen || current.expires != null;
      // After a damaged update, the revision we know can be newer than the
      // text we hid. Its repaired text must get its own expiry decision.
      if (!hasLifetime || _provisional?[id] != revision) {
        _provisional?.remove(id);
      }
      _reports[id] = (
        card: hasLifetime ? current : null,
        revision: revision,
        end: current.expiresOpen ? null : current.expires,
        ended: !hasLifetime,
      );
    }
    if (cards is PartialEventCards) {
      for (final id in cards.cancelledIds) {
        if (!_knownOrFits(id)) continue;
        _provisional?.remove(id);
        _reports[id] = null;
      }
      for (final update in cards.unreadableUpdates) {
        final id = update.id;
        if (!_knownOrFits(id)) continue;
        final old = _reports[id];
        if (old == null && _reports.containsKey(id)) continue;
        final card = old?.card;
        // A damaged type alone cannot displace an unrelated warning.
        // With no text left, still advance the revision: another damaged
        // report may supersede the one whose translation arrives next.
        if (!update.needsNewText &&
            card != null &&
            !eventCanEndByUpdate(card.type, open: false)) {
          continue;
        }
        final order = old == null ? 1 : update.revision.compare(old.revision);
        if (order < 0 ||
            (order == 0 && (card == null || _matches(card, update.revision)))) {
          continue;
        }
        if (_provisional?[id] != update.revision) _provisional?.remove(id);
        _reports[id] = (
          card: null,
          revision: update.revision,
          end: order == 0 ? old?.end : null,
          ended: false,
        );
      }
      for (final deadline in cards.deadlines) {
        _applyDeadline(deadline);
      }
    }
    _prune(now);
  }

  static bool _matches(EventCard card, EventRevision revision) =>
      card.serial == revision.serial && card.send == revision.send;

  // A damaged translation can still end a warning. Track the new version
  // even if no earlier text is available, so a stale report cannot revive it.
  void _applyDeadline(EventDeadline deadline) {
    final id = deadline.id;
    if (!_knownOrFits(id)) return;
    final old = _reports[id];
    if (old == null && _reports.containsKey(id)) return;
    if (old != null) {
      final order = deadline.revision.compare(old.revision);
      if (order < 0 || (order == 0 && old.ended)) return;
    }
    // The previous text may have to disappear before the new report ends.
    // Keep the newer report's own deadline for when its text becomes readable.
    final previous = old?.revision == deadline.revision ? old?.end : null;
    var end = deadline.expires;
    if (previous != null && (end == null || previous.isBefore(end))) {
      end = previous;
    }
    // Even the type may be missing from this update. Only retain text
    // whose meaning cannot be reversed by the new report. Compare against
    // the text's own revision, which can lag the last recovered deadline.
    final displayed = old?.card;
    final hidePrevious =
        displayed != null &&
        !_matches(displayed, deadline.revision) &&
        eventCanEndByUpdate(displayed.type, open: end == null);
    _reports[id] = (
      card: hidePrevious ? null : displayed?.withDeadline(end),
      revision: deadline.revision,
      end: end,
      ended: false,
    );
  }

  void _prune(DateTime now) {
    _next = null;
    _reports.updateAll((id, notice) {
      if (notice == null || notice.ended) return notice;
      final end = notice.end;
      if (end != null) {
        if (!end.isAfter(now)) {
          _sorted = null;
          if (_provisional case final pending?) {
            pending[id] = notice.revision;
            return notice;
          }
          return (
            card: null,
            revision: notice.revision,
            end: null,
            ended: true,
          );
        }
        if (_next == null || end.isBefore(_next!)) _next = end;
      }
      final displayedEnd = notice.card?.expires;
      if (displayedEnd != null && (end == null || displayedEnd.isBefore(end))) {
        if (!displayedEnd.isAfter(now)) {
          _sorted = null;
          if (_provisional case final pending?) {
            final displayed = notice.card!;
            pending[id] ??= (serial: displayed.serial, send: displayed.send);
            return notice;
          }
          return (
            card: null,
            revision: notice.revision,
            end: end,
            ended: false,
          );
        }
        if (_next == null || displayedEnd.isBefore(_next!)) {
          _next = displayedEnd;
        }
      }
      return notice;
    });
  }

  DateTime? expire(DateTime now) {
    if (_next != null && !_next!.isAfter(now)) _prune(now);
    return _next;
  }

  List<EventCard> events(DateTime now) {
    expire(now);
    return _sorted ??= List.unmodifiable(
      <EventCard>[
        for (final notice in _reports.values)
          if (notice?.card case final card? when _provisional?[card.id] == null)
            card,
      ]..sort((a, b) {
        final bySend = b.send.compareTo(a.send);
        return bySend != 0 ? bySend : b.id.compareTo(a.id);
      }),
    );
  }
}
