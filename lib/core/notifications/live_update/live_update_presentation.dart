/// What an Android 16 Live Update says and looks like for one EEW report —
/// every rule of notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §3 and §3.1
/// in one place, decided before anything native is touched.
///
/// The layout is fixed; a value that is missing reads `—` in the place it
/// would have taken, so nothing moves and no line changes its wording between
/// reports:
///
/// | where | what |
/// |---|---|
/// | title | kind, `序號/同時數` while two or more quakes are shown at once, report number: `緊急地震速報 #3`, `緊急地震速報 1/2 #3`, `地震速報 #6(最終)`, `取消報 #2(取消)` |
/// | header (subText) | source, and TREM's precision: `TREM · 精度可用` |
/// | status-bar chip | the countdown to the S wave, then `抵達`; or `取消` / `未提供` |
/// | expanded text, line 1 | epicentre · magnitude · depth · origin time |
/// | line 2 (bold) | local intensity · ■ maximum estimate |
/// | line 3 (TREM) | the note (§3.1), or `—` |
/// | line 4 (TREM) | the disclaimer |
/// | large icon | the local intensity block, white-ringed when NSSPE observed the device's township |
/// | accent (`setColor`) | the kind's colour |
///
/// CWA has no note and no disclaimer, so its text is the first two lines.
///
/// The title is the one place the kind appears, and both layouts — and the
/// collapsed notification — show it; the status-bar chip never carries the
/// kind, so `1/2` stays out of it.
///
/// **Android 17 and later**, when the notification will be promoted, lays the
/// same report out with `Notification.MetricStyle` instead ([LiveUpdateMetrics]):
/// the title, a header naming the source, precision and epicentre, and three
/// metrics — local intensity · arrival · maximum estimate, the arrival the
/// critical one the status-bar chip shows. That layout has no room for the
/// depth, the origin time, the note, the disclaimer or the intensity block,
/// and the design leaves them out. Unpromoted, MetricStyle collapses into one
/// line of bare values with no labels, which would not say which intensity is
/// which; native code then keeps the four-line layout above.
///
/// **Once the event ends** (`e`) the same card stays, with its last content,
/// but leaves the status bar: it is no longer ongoing or promoted, so it has
/// no chip, and the chip's word — `抵達`, `取消`, `未提供` — leads the header
/// instead. It never times out; the user swipes it away ([LiveUpdatePresentation.ended]).
///
/// The app's own estimate at the device — the intensity and the S-wave
/// arrival from `estimateLocalShaking` — is computed outside this layer and
/// handed in as a [LiveUpdateLocalEstimate]. Native code draws exactly this
/// and decides nothing but the moment the countdown becomes `抵達`, which only
/// the device clock can see.
library;

import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';

/// What a report is. Read from the alert flag, except that a cancel is a
/// cancel.
enum LiveUpdateKind {
  /// Alert — 緊急地震速報.
  warning,

  /// No alert — 地震速報.
  forecast,

  /// 取消報.
  cancelled,
}

/// How far TREM's epicentre can be trusted.
enum LiveUpdatePrecision {
  /// RK 3–4.
  usable,

  /// RK 1–2.
  low,

  /// M1.0 with no source-parameter estimate: the epicentre is a placeholder.
  assumed,
}

/// The status-bar chip and the header's time, as native code needs them.
sealed class LiveUpdateChip {
  const LiveUpdateChip();
}

/// Count down to [arrival]; at [arrival] show [arrivedText] instead.
final class LiveUpdateCountdown extends LiveUpdateChip {
  const LiveUpdateCountdown({required this.arrival, required this.arrivedText});

  final DateTime arrival;
  final String arrivedText;
}

/// A fixed word where the countdown would be: 取消 or 未提供.
final class LiveUpdateChipText extends LiveUpdateChip {
  const LiveUpdateChipText(this.text);

  final String text;
}

/// The local intensity block, drawn natively as the large icon.
final class LiveUpdateTile {
  const LiveUpdateTile({
    required this.digit,
    required this.suffix,
    required this.background,
    required this.foreground,
    required this.ringed,
  });

  /// The big glyph: `5`, or `—` when the intensity is undetermined.
  final String digit;

  /// The small glyph after it: `弱`, `級`, `−` — empty where the language
  /// writes the level as a bare number.
  final String suffix;

  /// ARGB.
  final int background;

  /// ARGB.
  final int foreground;

  /// NSSPE observed the device's own township: a white ring, kept apart from
  /// the block by a ring of the notification's background.
  final bool ringed;
}

/// Each value the display shows, before it is laid out — what the shared
/// vectors' `expected` block names, one to one.
final class LiveUpdateFields {
  const LiveUpdateFields({
    required this.kind,
    required this.concurrency,
    required this.report,
    required this.source,
    required this.precision,
    required this.epicenter,
    required this.magnitude,
    required this.depth,
    required this.originTime,
    required this.maxEstimate,
    required this.localIntensity,
    required this.localLabel,
    required this.ring,
    required this.note,
    required this.disclaimer,
    required this.kindColor,
  });

  final String kind;

  /// `序號/同時數` (§3, 多個地震) while the device's township shows two or more
  /// earthquakes from this source at once — `1/2`; null otherwise.
  final String? concurrency;

  final String report;
  final String source;

  /// TREM's precision; null for CWA, a cancel, or no RK.
  final String? precision;
  final String epicenter;
  final String magnitude;
  final String depth;

  /// `HH:mm:ss` on Taiwan's clock, or `—`.
  final String originTime;
  final String maxEstimate;
  final String localIntensity;
  final String localLabel;
  final bool ring;

  /// TREM's note (§3.1); null when none applies, and always for CWA.
  final String? note;

  /// TREM's disclaimer; null for CWA.
  final String? disclaimer;

  /// The kind's colour (§3), ARGB — what the shared vectors call `kindColor`.
  /// The notification itself is tinted with [LiveUpdatePresentation.accent].
  final int kindColor;
}

/// A metric's value on the Android 17 layout.
sealed class LiveUpdateMetricValue {
  const LiveUpdateMetricValue();
}

/// A fixed value — an intensity like `5弱` (the level word is part of the
/// value, not a unit), or `抵達` / `未提供` / `取消`.
final class LiveUpdateMetricText extends LiveUpdateMetricValue {
  const LiveUpdateMetricText(this.text);

  final String text;
}

/// A countdown to [arrival]; from [arrival] on, the fixed [arrivedText].
final class LiveUpdateMetricCountdown extends LiveUpdateMetricValue {
  const LiveUpdateMetricCountdown({
    required this.arrival,
    required this.arrivedText,
  });

  final DateTime arrival;
  final String arrivedText;
}

/// One labelled value on the Android 17 layout.
final class LiveUpdateMetric {
  const LiveUpdateMetric(this.label, this.value);

  final String label;
  final LiveUpdateMetricValue value;
}

/// The Android 17 `MetricStyle` layout: a header and always the same three
/// metrics in the same places — local intensity, arrival, maximum estimate —
/// with `—` where a value is missing.
final class LiveUpdateMetrics {
  const LiveUpdateMetrics({
    required this.subText,
    required this.metrics,
    required this.criticalIndex,
  });

  /// Source · precision · epicentre and magnitude; the source alone on a
  /// cancel.
  final String subText;

  /// Exactly [count] metrics, in order.
  final List<LiveUpdateMetric> metrics;

  /// The metric the status-bar chip shows: the arrival.
  final int criticalIndex;

  static const int count = 3;
  static const int arrivalIndex = 1;
}

/// One Live Update, fully decided.
final class LiveUpdatePresentation {
  const LiveUpdatePresentation({
    required this.key,
    required this.ts,
    required this.kind,
    required this.fields,
    required this.title,
    required this.subText,
    required this.lines,
    required this.accent,
    required this.maxMarkerColor,
    required this.tile,
    required this.chip,
    required this.metrics,
    required this.expiresAt,
    required this.timeoutAt,
    required this.ended,
    required this.channelName,
    required this.channelDescription,
  });

  /// One notification per source and event: `trem:1150000123`. Every report
  /// of that event replaces the last; CWA and TREM never share one.
  final String key;

  /// The push's `ts` (unix seconds), by which native code orders an event's
  /// pushes: one not above the last it applied for this event is dropped.
  final int ts;

  final LiveUpdateKind kind;
  final LiveUpdateFields fields;
  final String title;
  final String subText;

  /// The expanded text: four lines for TREM, two for CWA, always in the same
  /// order.
  final List<String> lines;

  /// The notification's tint, ARGB (`setColor`) — the only colour Android
  /// lets a promoted notification carry besides its icons. The kind's colour,
  /// lifted where that would not read ([LiveUpdateColors.accentTremLow],
  /// [LiveUpdateColors.accentCancelled]).
  final int accent;

  /// The colour of the [maxMarker] square on line 2, ARGB.
  final int maxMarkerColor;

  final LiveUpdateTile tile;
  final LiveUpdateChip chip;

  /// The same report on Android 17's `MetricStyle` layout.
  final LiveUpdateMetrics metrics;

  /// The last instant this push may be drawn at all ([notAfterOf]): one for
  /// an earthquake older than [liveUpdateMaxAge] is not drawn.
  final DateTime expiresAt;

  /// When the notification removes itself unless a later push replaces it
  /// ([timeoutOf]): the backstop for an end that never arrives, so an
  /// ongoing notification nobody updates cannot go on presenting an
  /// earthquake that is over as current. Null once the event has [ended]:
  /// the card is the user's to clear.
  final DateTime? timeoutAt;

  /// The event is over (`e`): the card leaves the status bar — no longer
  /// ongoing or promoted, as the iOS Dynamic Island goes at an end — and
  /// stays in the notification shade, its last content, until the user
  /// swipes it away. Seeing it is how they learn there was an earthquake
  /// (notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §9.8 rule 6).
  final bool ended;

  final String channelName;
  final String channelDescription;

  /// The square before 最大預估 on line 2, coloured natively by
  /// [maxMarkerColor] — a marker for the estimate, not a second block.
  static const String maxMarker = '■';
}

/// The kinds' colours, the notification's tint, and the placeholder grey.
abstract final class LiveUpdateColors {
  /// The kind's colour (§3), as the shared vectors' `kindColor` names it.
  static const int warning = 0xFFFF0000;
  static const int cwaForecast = 0xFFFFAA00;
  static const int tremUsable = 0xFFFFC800;
  static const int tremLow = 0xFF003264;
  static const int cancelled = 0xFF48484A;

  /// The tint Android's design gives the notification (`setColor`, which
  /// colours the small icon, the app name and the chip) where the kind's own
  /// colour would not read: the navy and the dark grey sink into a dark
  /// notification shade, so the Android cards lift them. The other kinds tint
  /// with their own colour.
  static const int accentTremLow = 0xFF4A8FE7;
  static const int accentCancelled = 0xFF8E8E93;

  /// A block or marker with no intensity behind it.
  static const int none = 0xFF48484A;

  static const int white = 0xFFFFFFFF;
  static const int black = 0xFF000000;

  /// The discrete intensity scale, 0–9.
  ///
  /// The published CWA colours, deliberately not the user's colour-vision
  /// correction: a push is drawn in a background isolate that never loads that
  /// setting, and one event must not change colour depending on whether the
  /// app happened to be open when a report arrived.
  static int intensity(int level) =>
      IntensityColors.published(level).toARGB32();

  /// Black on 4, 5弱 and 5強; white on everything else.
  static int onIntensity(int level) => level >= 4 && level <= 6 ? black : white;
}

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
      _IntensityWords(l10n).label(report.localNsspe),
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

/// Decides the Live Update for [push], worded in [l10n], as of [now] —
/// calibrated time, the clock the server stamps with — with [local] the
/// app's own estimate at the device (null when there is no position, or the
/// report needs none).
LiveUpdatePresentation presentLiveUpdate(
  LiveUpdatePush push,
  AppLocalizations l10n, {
  required DateTime now,
  required LiveUpdateLocalEstimate? local,
}) {
  final report = push.report;
  final isTrem = push.source == LiveUpdateSource.trem;
  final cancelled = report.isCancelled;
  final kind = cancelled
      ? LiveUpdateKind.cancelled
      : report.isAlert
      ? LiveUpdateKind.warning
      : LiveUpdateKind.forecast;
  final noSource = hasNoSourceParameters(push);
  final precision = precisionOf(push);
  final words = _IntensityWords(l10n);
  String levelText(int? level) =>
      level == null ? liveUpdatePlaceholder : words.label(level);

  final localLevel = localLevelOf(push, local);
  final maxLevel = cancelled ? null : report.maxEstimate;
  final ring = isTrem && !cancelled && report.localNsspe > 0;
  final hideParameters = cancelled || noSource;

  final kindColor = switch (kind) {
    LiveUpdateKind.cancelled => LiveUpdateColors.cancelled,
    LiveUpdateKind.warning => LiveUpdateColors.warning,
    LiveUpdateKind.forecast when !isTrem => LiveUpdateColors.cwaForecast,
    LiveUpdateKind.forecast when precision == LiveUpdatePrecision.usable =>
      LiveUpdateColors.tremUsable,
    LiveUpdateKind.forecast => LiveUpdateColors.tremLow,
  };
  final accent = switch (kindColor) {
    LiveUpdateColors.tremLow => LiveUpdateColors.accentTremLow,
    LiveUpdateColors.cancelled => LiveUpdateColors.accentCancelled,
    _ => kindColor,
  };

  final fields = LiveUpdateFields(
    kind: switch (kind) {
      LiveUpdateKind.warning => l10n.liveUpdateKindWarning,
      LiveUpdateKind.forecast => l10n.liveUpdateKindForecast,
      LiveUpdateKind.cancelled => l10n.liveUpdateKindCancelled,
    },
    concurrency: concurrencyOf(report),
    report: cancelled
        ? l10n.liveUpdateSerialCancelled(report.serial)
        : report.isFinal
        ? l10n.liveUpdateSerialFinal(report.serial)
        : '#${report.serial}',
    source: isTrem ? 'TREM' : l10n.liveUpdateSourceCwa,
    precision: switch (precision) {
      null => null,
      LiveUpdatePrecision.usable => l10n.liveUpdatePrecisionUsable,
      LiveUpdatePrecision.low => l10n.liveUpdatePrecisionLow,
      LiveUpdatePrecision.assumed => l10n.liveUpdatePrecisionAssumed,
    },
    epicenter: cancelled
        ? liveUpdatePlaceholder
        : noSource
        ? l10n.liveUpdateNoSourceParameters
        : report.epicenter ?? liveUpdatePlaceholder,
    magnitude: switch (report.magnitude) {
      final double m when !hideParameters => 'M${m.toStringAsFixed(1)}',
      _ => 'M$liveUpdatePlaceholder',
    },
    depth: switch (report.depthKm) {
      final int d when !hideParameters => '$d km',
      _ => '$liveUpdatePlaceholder km',
    },
    originTime: _taipeiClock(report.originTime),
    maxEstimate: levelText(maxLevel),
    localIntensity: levelText(localLevel),
    localLabel: ring ? l10n.liveUpdateLocalRealtime : l10n.eewLocalIntensity,
    ring: ring,
    note: isTrem ? tremNote(push, local, l10n) : null,
    disclaimer: isTrem ? l10n.liveUpdateDisclaimer : null,
    kindColor: kindColor,
  );

  final lines = [
    [
      fields.epicenter,
      fields.magnitude,
      fields.depth,
      fields.originTime,
    ].join(_separator),
    '${fields.localLabel} ${fields.localIntensity}$_separator'
        '${LiveUpdatePresentation.maxMarker} '
        '${l10n.liveUpdateMaxEstimate} ${fields.maxEstimate}',
    if (isTrem) ...[fields.note ?? liveUpdatePlaceholder, fields.disclaimer!],
  ];

  final tile = localLevel == null
      ? LiveUpdateTile(
          digit: liveUpdatePlaceholder,
          suffix: '',
          background: LiveUpdateColors.none,
          foreground: LiveUpdateColors.white,
          ringed: ring,
        )
      : LiveUpdateTile(
          digit: words.digit(localLevel),
          suffix: words.suffix(localLevel),
          background: LiveUpdateColors.intensity(localLevel),
          foreground: LiveUpdateColors.onIntensity(localLevel),
          ringed: ring,
        );

  final estimate = needsLocalEstimate(push) ? local : null;
  final LiveUpdateChip chip;
  if (cancelled) {
    chip = LiveUpdateChipText(l10n.liveUpdateCancelledChip);
  } else if (estimate == null) {
    // No source parameters, no epicentre, or no position to measure from.
    chip = LiveUpdateChipText(l10n.liveUpdateNotProvided);
  } else {
    chip = LiveUpdateCountdown(
      arrival: estimate.arrival,
      arrivedText: l10n.liveUpdateArrived,
    );
  }

  final place = noSource
      ? fields.epicenter
      : '${fields.epicenter} ${fields.magnitude}';
  final metrics = LiveUpdateMetrics(
    subText: cancelled
        ? fields.source
        : [fields.source, ?fields.precision, place].join(_separator),
    metrics: [
      LiveUpdateMetric(
        fields.localLabel,
        LiveUpdateMetricText(fields.localIntensity),
      ),
      LiveUpdateMetric(l10n.liveUpdateArrivalLabel, switch (chip) {
        LiveUpdateCountdown(:final arrival, :final arrivedText) =>
          LiveUpdateMetricCountdown(arrival: arrival, arrivedText: arrivedText),
        LiveUpdateChipText(:final text) => LiveUpdateMetricText(text),
      }),
      LiveUpdateMetric(
        l10n.liveUpdateMaxEstimate,
        LiveUpdateMetricText(fields.maxEstimate),
      ),
    ],
    criticalIndex: LiveUpdateMetrics.arrivalIndex,
  );

  return LiveUpdatePresentation(
    key: liveUpdateKey(push.source, push.eventId),
    ts: push.ts,
    kind: kind,
    fields: fields,
    title: [fields.kind, ?fields.concurrency, fields.report].join(' '),
    subText: fields.precision == null
        ? fields.source
        : '${fields.source}$_separator${fields.precision}',
    lines: lines,
    accent: accent,
    maxMarkerColor: maxLevel == null
        ? LiveUpdateColors.none
        : LiveUpdateColors.intensity(maxLevel),
    tile: tile,
    chip: chip,
    metrics: metrics,
    expiresAt: notAfterOf(push),
    timeoutAt: timeoutOf(push, now: now),
    ended: push.action == LiveUpdateAction.end,
    channelName: l10n.liveUpdateChannelName,
    channelDescription: l10n.liveUpdateChannelDescription,
  );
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

const String _separator = ' · ';

/// `HH:mm:ss` of [utc] on Taiwan's clock, whatever the device's time zone.
String _taipeiClock(DateTime utc) {
  final taipei = utc.toUtc().add(const Duration(hours: 8));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(taipei.hour)}:${two(taipei.minute)}:${two(taipei.second)}';
}

/// The 0–9 scale in [l10n]'s words: `0級`, `4級`, `5弱`, `5−`.
final class _IntensityWords {
  const _IntensityWords(this.l10n);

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
