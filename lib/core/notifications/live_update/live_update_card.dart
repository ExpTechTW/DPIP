/// What one Live Update is made of, before anything native is touched: the
/// values native code draws, and the colours they are drawn in. What a report
/// puts in them is decided in `live_update_presentation.dart`.
library;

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

  /// The last instant this push may be drawn at all (`notAfterOf`): one for
  /// an earthquake older than `liveUpdateMaxAge` is not drawn.
  final DateTime expiresAt;

  /// When the notification removes itself unless a later push replaces it
  /// (`timeoutOf`): the backstop for an end that never arrives, so an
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
