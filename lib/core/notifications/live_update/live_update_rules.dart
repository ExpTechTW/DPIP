/// The rules a Live Update follows, one function each: what a report's values
/// mean, which note it carries, and how long its card stays
/// (notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §3 and §3.1).
library;

import 'package:dpip/core/notifications/live_update/live_update_card.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

/// How long a live card stays after the latest push, if nothing else comes.
///
/// The server keeps the card current until it ends the event — a new report,
/// the arrival redraw, and a keepalive at least every 60 s (notify-server-go
/// `docs/LIVE_ACTIVITY_PAYLOAD.md` §9.8) — then sends `e` 250 s after the
/// last TREM report, 240 s after the last CWA one. So this only matters when
/// pushes stop arriving: 200 s outlasts two lost keepalives (the third is due
/// at 180 s, plus the seconds a delivery takes), and a card whose end was
/// lost stays live no longer than that.
const Duration liveUpdateTimeout = Duration(seconds: 200);

/// The oldest earthquake a push is drawn for, from its origin.
///
/// An event's pushes span its reports, then 250 s to its end, keepalives in
/// between — minutes, never anywhere near this. A push older than this was
/// delivered very late, and is not about anything still going. It also keeps
/// the native order and dismissal intact: `LiveUpdateStore` forgets an event
/// an hour after its last push, and a push this old is refused before the
/// store is asked, so a late one cannot bring back a card the user swiped
/// away. Half the store's hour, so the device's and the server's clocks
/// disagreeing cannot close the gap.
const Duration liveUpdateMaxAge = Duration(minutes: 30);

/// The placeholder for a value the report does not have.
const String liveUpdatePlaceholder = '—';

/// M1.0 is TREM's placeholder for "no source parameters", and its depth comes
/// with it (§3, §8-1).
bool hasNoSourceParameters(LiveUpdatePush push) =>
    push.source == LiveUpdateSource.trem && push.report.magnitude == 1.0;

/// Whether the app's own estimate means anything for [push]: not for a
/// cancel, not without source parameters, not without an epicentre.
bool needsLocalEstimate(LiveUpdatePush push) {
  final report = push.report;
  return !report.isCancelled &&
      !hasNoSourceParameters(push) &&
      report.latitude != null &&
      report.longitude != null &&
      report.magnitude != null &&
      report.depthKm != null;
}

/// TREM's precision; null for CWA, a cancel, or a report with no RK.
LiveUpdatePrecision? precisionOf(LiveUpdatePush push) {
  if (push.source != LiveUpdateSource.trem || push.report.isCancelled) {
    return null;
  }
  if (hasNoSourceParameters(push)) return LiveUpdatePrecision.assumed;
  return switch (push.report.rk) {
    1 || 2 => LiveUpdatePrecision.low,
    3 || 4 => LiveUpdatePrecision.usable,
    _ => null,
  };
}

/// The local intensity (§3): CWA's is the app's estimate; TREM's is the
/// higher of the app's estimate and the local NSSPE, or the local NSSPE alone
/// without source parameters, where 0 is undetermined. Null is undetermined.
int? localLevelOf(LiveUpdatePush push, LiveUpdateLocalEstimate? local) {
  final report = push.report;
  if (report.isCancelled) return null;
  final estimate = needsLocalEstimate(push) ? local?.level : null;
  if (push.source == LiveUpdateSource.cwa) return estimate;
  final observed = report.localNsspe > 0 ? report.localNsspe : null;
  if (hasNoSourceParameters(push)) return observed;
  if (estimate == null) return observed;
  if (observed == null) return estimate;
  return estimate >= observed ? estimate : observed;
}

/// TREM's note (§3.1): the first rule that matches, in order. "The model"
/// here is the app's own estimate at the device, counted as 0 when there is
/// none — so ④ agrees with the white ring and the local intensity, which is
/// deliberately not what trem-monitor compares.
String? tremNote(
  LiveUpdatePush push,
  LiveUpdateLocalEstimate? local,
  AppLocalizations l10n,
) {
  final report = push.report;
  final max = report.maxEstimate;
  final lowPrecision = report.rk == 1 || report.rk == 2;
  final estimate = needsLocalEstimate(push) ? local?.level ?? 0 : 0;
  // ⓪ cancelled — always the fixed sentence; the publisher's comment is not
  // sent (§8-2).
  if (report.isCancelled) return l10n.liveUpdateNoteCancelled;
  // ① the alert's last report.
  if (report.isFinal && report.isAlert) return l10n.liveUpdateNoteFinal;
  // ② 6弱 or above anywhere.
  if (max != null && max >= 7) return l10n.liveUpdateNoteSevere;
  // ③ the event's first alert report.
  if (report.firstAlertSerial != null &&
      report.serial == report.firstAlertSerial) {
    return l10n.liveUpdateNoteFirstAlert;
  }
  // ④ the device's township observed above the app's estimate there.
  if (report.localNsspe > estimate) {
    return l10n.liveUpdateNoteNsspe(
      LiveUpdateIntensityWords(l10n).label(report.localNsspe),
    );
  }
  // ⑤ an NSSPE observation exists.
  if (report.hasNsspe) return l10n.liveUpdateNoteDirect;
  // ⑥⑦ precision below usable: with an estimate → direct; without → imprecise.
  if (lowPrecision && max != null && max > 0) return l10n.liveUpdateNoteDirect;
  if (lowPrecision) return l10n.liveUpdateNoteLowPrecision;
  // ⑧ an alert that matched nothing above.
  if (report.isAlert) return l10n.liveUpdateNoteFirstAlert;
  return null;
}

/// `序號/同時數` for [report], shown after the kind (§3) only while 同時數 is 2
/// or more; nothing for 1, for a field that is empty or absent, or for a
/// 序號 that does not fit within it.
String? concurrencyOf(LiveUpdateReport report) {
  final sequence = report.sequence;
  final concurrent = report.concurrent;
  if (sequence == null || concurrent == null || concurrent < 2) return null;
  if (sequence > concurrent) return null;
  return '$sequence/$concurrent';
}

/// The last instant [push] may be drawn: [liveUpdateMaxAge] after its
/// earthquake's origin.
DateTime notAfterOf(LiveUpdatePush push) =>
    push.report.originTime.add(liveUpdateMaxAge);

/// When the card drawn for [push] at [now] removes itself unless a later push
/// replaces it; null for never.
///
/// An end (`e`) never: the ended card is the user's to clear. Anything else —
/// a final report and a cancel included, which the server follows with its
/// end — stays [liveUpdateTimeout] past this push: each push moves it on, so a
/// live card lasts as long as the server keeps it current, and no longer.
DateTime? timeoutOf(LiveUpdatePush push, {required DateTime now}) =>
    push.action == LiveUpdateAction.end ? null : now.add(liveUpdateTimeout);

/// The 0–9 scale in [l10n]'s words: `0級`, `4級`, `5弱`, `5−`.
final class LiveUpdateIntensityWords {
  const LiveUpdateIntensityWords(this.l10n);

  final AppLocalizations l10n;

  /// The number: 5弱 and 5強 are both `5`, 7 is `7`.
  String digit(int level) => switch (level) {
    5 || 6 => '5',
    7 || 8 => '6',
    9 => '7',
    _ => '$level',
  };

  /// 弱 for 5弱 / 6弱, 強 for 5強 / 6強, the plain level word otherwise.
  String suffix(int level) => switch (level) {
    5 || 7 => l10n.liveUpdateIntensityLowerSuffix,
    6 || 8 => l10n.liveUpdateIntensityUpperSuffix,
    _ => l10n.liveUpdateIntensityLevelSuffix,
  };

  String label(int level) => '${digit(level)}${suffix(level)}';
}
