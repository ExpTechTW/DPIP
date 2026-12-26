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

import 'package:dpip/core/format.dart';
import 'package:dpip/core/notifications/live_update/live_update_card.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_rules.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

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
  final kind = _kindOf(report);
  final noSource = hasNoSourceParameters(push);
  final precision = precisionOf(push);
  final words = LiveUpdateIntensityWords(l10n);
  String levelText(int? level) =>
      level == null ? liveUpdatePlaceholder : words.label(level);

  final localLevel = localLevelOf(push, local);
  final maxLevel = cancelled ? null : report.maxEstimate;
  final ring = isTrem && !cancelled && report.localNsspe > 0;
  final hideParameters = cancelled || noSource;

  final kindColor = _kindColorOf(kind, isTrem: isTrem, precision: precision);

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

  final chip = _chipOf(push, local, l10n);

  return LiveUpdatePresentation(
    key: liveUpdateKey(push.source, push.eventId),
    ts: push.ts,
    kind: kind,
    fields: fields,
    title: [fields.kind, ?fields.concurrency, fields.report].join(' '),
    subText: fields.precision == null
        ? fields.source
        : '${fields.source}$_separator${fields.precision}',
    lines: _linesOf(fields, l10n, isTrem: isTrem),
    accent: _accentOf(kindColor),
    maxMarkerColor: maxLevel == null
        ? LiveUpdateColors.none
        : LiveUpdateColors.intensity(maxLevel),
    tile: _tileOf(localLevel, words, ringed: ring),
    chip: chip,
    metrics: _metricsOf(
      fields,
      chip,
      l10n,
      cancelled: cancelled,
      noSource: noSource,
    ),
    expiresAt: notAfterOf(push),
    timeoutAt: timeoutOf(push, now: now),
    ended: push.action == LiveUpdateAction.end,
    channelName: l10n.liveUpdateChannelName,
    channelDescription: l10n.liveUpdateChannelDescription,
  );
}

/// A cancel is a cancel, whatever its alert flag says.
LiveUpdateKind _kindOf(LiveUpdateReport report) => report.isCancelled
    ? LiveUpdateKind.cancelled
    : report.isAlert
    ? LiveUpdateKind.warning
    : LiveUpdateKind.forecast;

/// The kind's colour (§3).
int _kindColorOf(
  LiveUpdateKind kind, {
  required bool isTrem,
  required LiveUpdatePrecision? precision,
}) => switch (kind) {
  LiveUpdateKind.cancelled => LiveUpdateColors.cancelled,
  LiveUpdateKind.warning => LiveUpdateColors.warning,
  LiveUpdateKind.forecast when !isTrem => LiveUpdateColors.cwaForecast,
  LiveUpdateKind.forecast when precision == LiveUpdatePrecision.usable =>
    LiveUpdateColors.tremUsable,
  LiveUpdateKind.forecast => LiveUpdateColors.tremLow,
};

/// The notification's tint for [kindColor]: itself, or its lifted step.
int _accentOf(int kindColor) => switch (kindColor) {
  LiveUpdateColors.tremLow => LiveUpdateColors.accentTremLow,
  LiveUpdateColors.cancelled => LiveUpdateColors.accentCancelled,
  _ => kindColor,
};

/// The expanded text: two lines, and TREM's note and disclaimer below them.
List<String> _linesOf(
  LiveUpdateFields fields,
  AppLocalizations l10n, {
  required bool isTrem,
}) => [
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

/// The large icon: the block of [level], or a grey `—` when undetermined.
LiveUpdateTile _tileOf(
  int? level,
  LiveUpdateIntensityWords words, {
  required bool ringed,
}) => level == null
    ? LiveUpdateTile(
        digit: liveUpdatePlaceholder,
        suffix: '',
        background: LiveUpdateColors.none,
        foreground: LiveUpdateColors.white,
        ringed: ringed,
      )
    : LiveUpdateTile(
        digit: words.digit(level),
        suffix: words.suffix(level),
        background: LiveUpdateColors.intensity(level),
        foreground: LiveUpdateColors.onIntensity(level),
        ringed: ringed,
      );

/// The status-bar chip: the countdown, or the word where it would be.
LiveUpdateChip _chipOf(
  LiveUpdatePush push,
  LiveUpdateLocalEstimate? local,
  AppLocalizations l10n,
) {
  if (push.report.isCancelled) {
    return LiveUpdateChipText(l10n.liveUpdateCancelledChip);
  }
  final estimate = needsLocalEstimate(push) ? local : null;
  if (estimate == null) {
    // No source parameters, no epicentre, or no position to measure from.
    return LiveUpdateChipText(l10n.liveUpdateNotProvided);
  }
  return LiveUpdateCountdown(
    arrival: estimate.arrival,
    arrivedText: l10n.liveUpdateArrived,
  );
}

/// The same report on Android 17's `MetricStyle` layout.
LiveUpdateMetrics _metricsOf(
  LiveUpdateFields fields,
  LiveUpdateChip chip,
  AppLocalizations l10n, {
  required bool cancelled,
  required bool noSource,
}) {
  final place = noSource
      ? fields.epicenter
      : '${fields.epicenter} ${fields.magnitude}';
  return LiveUpdateMetrics(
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
}

const String _separator = ' · ';

/// `HH:mm:ss` of [utc] on Taiwan's clock, whatever the device's time zone.
String _taipeiClock(DateTime utc) =>
    clockSecondsFormat.format(utc.toUtc().add(const Duration(hours: 8)));
