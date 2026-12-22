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
      final active = current.isActiveAt(now);
      _reports[id] = (
        card: active ? current : null,
        revision: revision,
        end: active && !current.expiresOpen ? current.expires : null,
        ended: !active,
      );
    }
    if (cards is PartialEventCards) {
      for (final id in cards.cancelledIds) {
        if (_knownOrFits(id)) _reports[id] = null;
      }
      for (final deadline in cards.deadlines) {
        _applyDeadline(deadline);
      }
    }
    _prune(now);
  }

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
    _reports[id] = (
      card: old?.card?.withDeadline(end),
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
      <EventCard>[for (final notice in _reports.values) ?notice?.card]
        ..sort((a, b) {
          final bySend = b.send.compareTo(a.send);
          return bySend != 0 ? bySend : b.id.compareTo(a.id);
        }),
    );
  }
}
