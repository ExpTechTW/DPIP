import 'dart:async';

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_trace.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

/// A horizontal, scrubbable timeline over a layer's [frames].
///
/// A ruler of ticks scrolls under a fixed centre scrubber; whichever frame sits
/// under the scrubber is the selection. Dragging updates the big time label
/// live and reports each crossed frame via [onSelected]. [onScrubbing] is true
/// while the finger is down / the fling is in flight and false on settle — raster
/// layers use that to opacity-GIF among residents without mounting cold frames.
/// The frame labelled "now" is the newest one at or before the present — the
/// last frame for observed data, and the latest already-due step of a forecast.
/// Forecast steps after it are "future", never presented as current.
///
/// Stateless about the map — it only turns [frames] + [selectedIndex] into a
/// scrub gesture, so `MapScaffold` can drive any layer's frames through it.
class MapTimeline extends StatefulWidget {
  const MapTimeline({
    super.key,
    required this.frames,
    required this.selectedIndex,
    required this.onSelected,
    this.onScrubbing,
    this.caption,
    this.framePeriod,
    this.dataTime,
    this.readyFrameId,
    this.timeFormat,
    this.itemExtent = _defaultSlotWidth,
  });

  /// Frames in chronological order (oldest first); must be non-empty.
  final List<MapFrame> frames;

  /// Index into [frames] currently under the scrubber.
  final int selectedIndex;

  /// Called with the newly-centred index when the scrubber crosses a frame.
  final ValueChanged<int> onSelected;

  /// `true` on scrub start / during drag; `false` when the scrub settles.
  final ValueChanged<bool>? onScrubbing;

  /// What the frame times are, shown above the date — "observed" by default,
  /// "forecast" for a forecast layer.
  final String? caption;

  /// Tick / big-label time format — defaults to HH:mm. A daily timeline (e.g.
  /// lunar phases) passes `M/d` so the ruler reads dates instead of a clock.
  final DateFormat? timeFormat;

  /// Slot width per frame — the scroll offset that centres frame `i` is
  /// `i * itemExtent` (the leading/trailing pads are symmetric). Radar frames
  /// sit 14 px apart; a daily timeline needs a wider slot to stay draggable.
  final double itemExtent;

  /// Default frame slot width.
  static const double _defaultSlotWidth = 14;

  /// How long one frame's data represents, when it is a period rather than a
  /// point. A next-hour forecast's frame at 21:00 covers 21:00–22:00, so the
  /// big time label renders that range instead of a bare instant. `null` keeps
  /// the point-in-time label.
  final Duration? framePeriod;

  /// When the frames behind this timeline were produced — a forecast model
  /// run's issue time (資料時間), distinct from the valid times the ruler
  /// scrubs. `null` hides the data-time line.
  final DateTime? dataTime;

  /// The raster frame whose visible tiles are fully rendered. When provided,
  /// the selected era/time stays neutral and shows a spinner until this id
  /// catches up with the frame under the scrubber. Non-raster timelines omit
  /// it and keep their normal colours.
  final ValueListenable<String?>? readyFrameId;

  @override
  State<MapTimeline> createState() => _MapTimelineState();
}

/// Visible feedback for the timeline's bounded latest-wins render queue.
///
/// Two different things stop map output from following the finger, and neither
/// is proof on its own. [reportDroppedFrame] means a scrub sample was coalesced
/// because an update was already waiting — that is one slow native call, not a
/// verdict on the input rate. [reportBlockedFrame] means the layer refused to
/// reveal the selected frame because its tiles were not resident: stronger
/// evidence, but the first cold frame of a scrub is ordinary, and pausing on it
/// told the user to slow down when the real cause was an unwarmed tile band.
///
/// So both feed one evidence counter — a refused reveal counting double — and
/// only [pauseThreshold] points inside a single [overloadWindow] pause output.
/// While paused, [reportScrubSample] keeps extending the pause; once
/// crossed-frame samples become sparse enough, the quiet timer resumes output.
/// Finger-up calls [resume] immediately.
final class TimelineScrubBackpressure extends ValueNotifier<bool> {
  TimelineScrubBackpressure({
    this.pauseThreshold = 3,
    this.overloadWindow = const Duration(milliseconds: 160),
    this.resumeDelay = const Duration(milliseconds: 120),
  }) : super(false);

  /// Stall evidence, in points, required before frame submission pauses.
  final int pauseThreshold;

  /// A gap this long means the earlier evidence was isolated, not sustained
  /// load, so the counter starts again from zero.
  final Duration overloadWindow;

  /// No crossed frame for this long means the finger has slowed enough.
  final Duration resumeDelay;

  /// What one coalesced queue sample is worth against [pauseThreshold].
  static const int _dropPoints = 1;

  /// What one unrevealable frame is worth. A refused reveal is direct proof
  /// that the map stopped following, so two of them pause where three drops
  /// are needed — but one alone, which is just a cold frame, does not.
  static const int _blockPoints = 2;

  int _stallPoints = 0;
  Timer? _overloadTimer;
  Timer? _resumeTimer;

  /// A scrub sample was coalesced because an update was already queued.
  void reportDroppedFrame() => _reportStall(_dropPoints);

  /// The selected raster frame could not be revealed — its viewport tiles were
  /// not resident, so the previous timestamp is still what the map draws.
  void reportBlockedFrame() => _reportStall(_blockPoints);

  void _reportStall(int points) {
    if (value) {
      reportScrubSample();
      return;
    }

    _stallPoints += points;
    _overloadTimer?.cancel();
    _overloadTimer = Timer(overloadWindow, _clearStall);
    if (_stallPoints < pauseThreshold) return;

    _clearStall();
    value = true;
    _armResume();
  }

  /// Records timeline motion while output is actually suspended.
  void reportScrubSample() {
    if (value) _armResume();
  }

  void _armResume() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(resumeDelay, resume);
  }

  void _clearStall() {
    _overloadTimer?.cancel();
    _overloadTimer = null;
    _stallPoints = 0;
  }

  void resume() {
    _clearStall();
    _resumeTimer?.cancel();
    _resumeTimer = null;
    if (value) value = false;
  }

  @override
  void dispose() {
    _overloadTimer?.cancel();
    _resumeTimer?.cancel();
    super.dispose();
  }
}

/// A compact warning for placement immediately above and outside the timeline
/// surface. It does not block input and announces the pause as a live region.
class MapTimelineScrubPauseNotice extends StatelessWidget {
  const MapTimelineScrubPauseNotice({super.key, required this.paused});

  final ValueListenable<bool> paused;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: colors.onTertiaryContainer,
      fontWeight: FontWeight.w600,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: paused,
      builder: (context, paused, _) => AnimatedSwitcher(
        duration: AppMotion.fast,
        reverseDuration: AppMotion.fast,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: paused
            ? Semantics(
                key: const ValueKey('timeline-scrub-paused'),
                liveRegion: true,
                child: Material(
                  color: colors.tertiaryContainer,
                  elevation: 3,
                  borderRadius: AppRadius.medium,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: colors.onTertiaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            AppLocalizations.of(context).mapTimelineScrubPaused,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: textStyle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(key: ValueKey('timeline-scrub-running')),
      ),
    );
  }
}

class _MapTimelineState extends State<MapTimeline> {
  static final DateFormat _time = DateFormat('HH:mm');
  // Numeric so no locale symbol data is needed (as with [_time]).
  static final DateFormat _date = DateFormat('yyyy/MM/dd');
  // The data-time line: the model run's issue time, `8/11 14:00`.
  static final DateFormat _data = DateFormat('M/d HH:mm');

  static const double _rulerHeight = 48;

  /// A finger can land, start the 150 ms tick-alignment snap, and touch down
  /// again immediately. Reporting every intervening `ScrollEnd` as settled
  /// makes the map mount a new raster ring for each short stroke. Wait for a
  /// brief input-quiet window so a burst has one final cold load.
  static const Duration _settleQuietPeriod = Duration(milliseconds: 120);

  /// Formatted labels per frame, each made the first time it is shown and kept
  /// for the frame set.
  ///
  /// A scrub rebuilds this widget for every frame the finger crosses, and each
  /// rebuild lays out the whole visible ruler. Formatting dates in `build`
  /// re-ran `DateFormat` for every on-screen tick on every one of those frames —
  /// pure repeat work, since a frame's label never changes. Formatting the
  /// whole set up front was the other extreme: the frame list is re-fetched on
  /// every return to the map, and hundreds of frames were formatted for the few
  /// dozen that ever reach the screen.
  List<String?> _times = const [];
  List<String?> _dates = const [];
  List<String?> _rangeLabels = const [];

  void _resetLabels() {
    final count = widget.frames.length;
    _times = List<String?>.filled(count, null);
    _dates = List<String?>.filled(count, null);
    _rangeLabels = widget.framePeriod == null
        ? const []
        : List<String?>.filled(count, null);
  }

  /// Frame [index]'s time in the caller's local zone.
  ///
  /// A frame's [DateTime] may be minted in UTC (server timestamps, moon
  /// instants) or in local time — either way it expresses the same instant,
  /// and the ruler must read in the caller's local time, not in the UTC
  /// representation a `isUtc: true` value would print verbatim. toLocal is
  /// the identity for a local DateTime and the conversion for a UTC one.
  DateTime _localTime(int index) => widget.frames[index].time.toLocal();

  String _timeOf(int index) =>
      _times[index] ??= (widget.timeFormat ?? _time).format(_localTime(index));

  String _dateOf(int index) =>
      _dates[index] ??= _date.format(_localTime(index));

  /// The big time label: the selected instant, or — when the layer's frames
  /// each cover a period — the range that instant starts, so "21:00" is read
  /// as "21:00–22:00" rather than a point measurement.
  String get _bigLabel => _labelFor(_liveIndex);

  String _labelFor(int index) {
    final period = widget.framePeriod;
    if (period == null) return _timeOf(index);
    return _rangeLabels[index] ??=
        '${_timeOf(index)} – ${_time.format(_localTime(index).add(period))}';
  }

  /// What a screen reader announces for frame [index]: its era, the same time
  /// label the header shows, and its date — "Past 07:10, 2026/07/13".
  String _semanticValue(AppLocalizations l10n, int index, int nowIndex) =>
      l10n.mapTimelineSemanticsValue(
        _eraWord(l10n, _eraOf(index, nowIndex)),
        _labelFor(index),
        _dateOf(index),
      );

  static String _eraWord(AppLocalizations l10n, TimelineEra era) =>
      switch (era) {
        TimelineEra.past => l10n.mapTimelinePast,
        TimelineEra.now => l10n.mapTimelineNow,
        TimelineEra.future => l10n.mapTimelineFuture,
      };

  /// Moves the selection one frame by [delta] — the slider's increase and
  /// decrease actions, the only way a screen-reader user can scrub, since the
  /// ruler itself is a drag target with nothing to focus.
  ///
  /// Goes through the same scroll a finger would: the jump emits the usual
  /// start / update / end notifications, so [_onScroll] reports the frame and
  /// the scrub settles through its quiet window exactly as after a short
  /// fling. Only when the ruler has not laid out yet is the frame reported
  /// directly.
  void _step(int delta) {
    final target = (_liveIndex + delta).clamp(0, widget.frames.length - 1);
    if (target == _liveIndex) return;
    _centreOn(target, animate: false);
    if (_liveIndex != target) {
      _publishLiveIndex(target);
      widget.onSelected(target);
    }
  }

  @override
  void initState() {
    super.initState();
    _resetLabels();
  }

  /// Seeded so the first paint already sits on the selected frame (no flash),
  /// since `i * itemExtent` centres frame `i`.
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.selectedIndex * widget.itemExtent,
  );

  /// The frame under the scrubber right now — follows the live scroll so the
  /// label tracks the drag before it settles.
  ///
  /// A notifier, not a [setState]: crossing a cell used to rebuild every
  /// visible tick. The header and the two ticks whose emphasis changed are
  /// the only things that depend on it. The ruler itself rebuilds when the
  /// frame set, the theme, or which tick is "now" changes.
  late final ValueNotifier<int> _live = ValueNotifier(widget.selectedIndex);
  int get _liveIndex => _live.value;

  /// The "now" frame [_Tick] colours were built against. Recomputed on every
  /// parent build and on every crossed cell; a change rebuilds the ruler
  /// because the era colours are part of the tick set.
  int? _paintedNowIndex;
  bool _snapping = false;
  bool _scrubbing = false;
  int _snapGeneration = 0;
  Timer? _settleTimer;

  void _setScrubbing(bool value) {
    if (value) {
      _settleTimer?.cancel();
      _settleTimer = null;
    }
    if (_scrubbing == value) return;
    _scrubbing = value;
    widget.onScrubbing?.call(value);
  }

  void _scheduleSettled() {
    _settleTimer?.cancel();
    _settleTimer = Timer(_settleQuietPeriod, () {
      _settleTimer = null;
      if (mounted) _setScrubbing(false);
    });
  }

  @override
  void didUpdateWidget(covariant MapTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-centre on an external change (a new layer's frames, or a jump-to-now)
    // but not on the echo of our own onSelected, which already matches.
    final framesChanged = !identical(oldWidget.frames, widget.frames);
    if (framesChanged ||
        oldWidget.framePeriod != widget.framePeriod ||
        oldWidget.timeFormat != widget.timeFormat) {
      _resetLabels();
    }
    if (framesChanged || (widget.selectedIndex != _liveIndex && !_snapping)) {
      _live.value = widget.selectedIndex.clamp(0, widget.frames.length - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _centreOn(_liveIndex, animate: false);
      });
    }
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _snapGeneration++;
    _scroll.dispose();
    _live.dispose();
    super.dispose();
  }

  int get _centredIndex => (_scroll.offset / widget.itemExtent).round().clamp(
    0,
    widget.frames.length - 1,
  );

  void _centreOn(int index, {required bool animate}) {
    if (!_scroll.hasClients) return;
    final target = (index * widget.itemExtent).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if ((_scroll.offset - target).abs() < 0.5) return;
    if (animate) {
      final generation = ++_snapGeneration;
      _snapping = true;
      _scroll
          .animateTo(target, duration: AppMotion.fast, curve: Curves.easeOut)
          .whenComplete(() {
            if (mounted && generation == _snapGeneration) _snapping = false;
          });
    } else {
      _snapGeneration++;
      _snapping = false;
      _scroll.jumpTo(target);
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (!_scroll.hasClients) return false;
    final centred = _centredIndex;
    if (notification is ScrollStartNotification) {
      mapTrace(
        'timeline-widget',
        () =>
            'scroll-start drag=${notification.dragDetails != null} '
            'offset=${_scroll.offset.toStringAsFixed(1)} index=$centred',
      );
      if (notification.dragDetails != null) {
        // A real finger interrupts any driven snap. Its completion future may
        // still run, so invalidate that generation as well as the flag.
        _snapGeneration++;
        _snapping = false;
        _setScrubbing(true);
      } else if (!_snapping) {
        // Ballistic motion belongs to the gesture; a driven alignment snap
        // does not restart or cancel its quiet-period timer.
        _setScrubbing(true);
      }
    } else if (notification is ScrollUpdateNotification) {
      if (!_snapping) _setScrubbing(true);
      if (centred != _liveIndex) {
        mapTrace(
          'timeline-widget',
          () =>
              'scroll-select from=$_liveIndex to=$centred '
              'offset=${_scroll.offset.toStringAsFixed(1)}',
        );
        _publishLiveIndex(centred);
        // Compare against [_liveIndex] (before the update), never
        // [widget.selectedIndex]: the parent keeps that prop stale on purpose
        // (no setState during scrub). Guarding on the prop stuck the map on
        // now−1 when sliding back to the initial frame.
        widget.onSelected(centred);
      }
    } else if (notification is ScrollEndNotification && !_snapping) {
      mapTrace(
        'timeline-widget',
        () =>
            'scroll-end offset=${_scroll.offset.toStringAsFixed(1)} '
            'index=$centred live=$_liveIndex',
      );
      if (centred != _liveIndex) {
        _publishLiveIndex(centred);
        widget.onSelected(centred);
      }
      _centreOn(centred, animate: true);
      _scheduleSettled();
    }
    return false;
  }

  /// Moves the scrubber index. The ruler's ticks stay mounted; only the
  /// header and the emphasis of the two cells involved update. When the
  /// clock has crossed into another frame, the era colours are a different
  /// set and the ruler rebuilds, which is what a parent rebuild used to do
  /// on every cell.
  void _publishLiveIndex(int index) {
    final nowIndex = nowFrameIndex(widget.frames, now: AppTime.utc);
    if (nowIndex != _paintedNowIndex) {
      setState(() {
        _live.value = index;
        _paintedNowIndex = nowIndex;
      });
      return;
    }
    _live.value = index;
  }

  Widget _buildEraTime(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    TimelineEra era,
  ) {
    Widget buildFor(String? readyFrameId) {
      final loading =
          widget.readyFrameId != null &&
          readyFrameId != widget.frames[_liveIndex].id;
      final color = loading
          ? colors.onSurfaceVariant
          : _eraColor(era, theme.brightness);

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _eraWord(AppLocalizations.of(context), era),
                style: theme.textTheme.titleMedium?.copyWith(color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                _bigLabel,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox.square(
            dimension: 16,
            child: AnimatedOpacity(
              key: const ValueKey('timeline-frame-loading'),
              duration: AppMotion.fast,
              opacity: loading ? 1 : 0,
              child: TickerMode(
                enabled: loading,
                child: ExcludeSemantics(
                  excluding: !loading,
                  child: Semantics(
                    label: AppLocalizations.of(context).commonLoading,
                    liveRegion: true,
                    child: InlineLoading(size: 16, color: color),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final readiness = widget.readyFrameId;
    if (readiness == null) return buildFor(null);
    return ValueListenableBuilder<String?>(
      valueListenable: readiness,
      builder: (context, readyFrameId, _) => buildFor(readyFrameId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Asked of the calibrated clock rather than of the list, so a forecast's
    // "現在" lands on the present rather than on its furthest step — and the
    // clock resyncs on foreground, so returning from the background moves the
    // marker to the real now instead of the device clock's guess.
    final nowIndex = nowFrameIndex(widget.frames, now: AppTime.utc);
    _paintedNowIndex = nowIndex;
    final labelStep = (48 / widget.itemExtent).ceil();
    // The three era colours once per build, not once per tick: `_eraColor`
    // runs the colour-vision transform (a linear-light round trip when a
    // correction is on), and the ruler lays out dozens of ticks on every frame
    // the finger crosses. Same pure function of the same inputs, so each tick
    // gets exactly the colour it computed for itself before.
    final brightness = theme.brightness;
    final eraColors = (
      past: _eraColor(TimelineEra.past, brightness),
      now: _eraColor(TimelineEra.now, brightness),
      future: _eraColor(TimelineEra.future, brightness),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Left: 觀測 (label) over the selected date; right: the big time with
        // its era label (現在/歷史/未來) + HH:mm. FittedBox keeps the row on
        // one line on narrow screens instead of overflowing.
        ValueListenableBuilder<int>(
          valueListenable: _live,
          builder: (context, liveIndex, _) {
            final era = _eraOf(liveIndex, nowIndex);
            return FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.caption ?? l10n.mapTimelineObserved,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.dataTime case final dataTime?)
                        Text(
                          l10n.mapTimelineDataTime(_data.format(dataTime)),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.tertiary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      Text(
                        _dateOf(liveIndex),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _buildEraTime(context, theme, colors, era),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        // One adjustable node in place of a strip of tick labels: a screen
        // reader focuses "timeline, Past 07:10", and swiping up / down steps a
        // frame. The ruler's own semantics — dozens of time labels and a
        // horizontal scroll — would leave nothing to adjust.
        ValueListenableBuilder<int>(
          valueListenable: _live,
          builder: (context, liveIndex, ruler) {
            final last = widget.frames.length - 1;
            return Semantics(
              container: true,
              slider: true,
              label: l10n.mapTimelineSemanticsLabel,
              value: _semanticValue(l10n, liveIndex, nowIndex),
              increasedValue: liveIndex < last
                  ? _semanticValue(l10n, liveIndex + 1, nowIndex)
                  : null,
              decreasedValue: liveIndex > 0
                  ? _semanticValue(l10n, liveIndex - 1, nowIndex)
                  : null,
              onIncrease: liveIndex < last ? () => _step(1) : null,
              onDecrease: liveIndex > 0 ? () => _step(-1) : null,
              child: ExcludeSemantics(child: ruler),
            );
          },
          child: _buildRuler(theme, colors, nowIndex, labelStep, eraColors),
        ),
      ],
    );
  }

  Widget _buildRuler(
    ThemeData theme,
    ColorScheme colors,
    int nowIndex,
    int labelStep,
    ({Color past, Color now, Color future}) eraColors,
  ) {
    return SizedBox(
      height: _rulerHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final pad = (constraints.maxWidth - widget.itemExtent) / 2;
              // ListView.builder (not a Row) so a week of frames only ever
              // builds the ~dozens of ticks on screen. itemExtent keeps the
              // centring math: offset `i * itemExtent` centres frame `i`.
              return _TickEmphasis(
                live: _live,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: ListView.builder(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    physics: const _ScrubPhysics(),
                    // A tick is a hairline and a label — cheaper to repaint
                    // than to composite, and the whole ruler moves together
                    // when scrubbed, so per-child layers would all be
                    // invalidated at once anyway. Nothing here holds state
                    // worth keeping alive off screen either: [_Tick] is
                    // stateless and rebuilt from `frames` on demand.
                    addRepaintBoundaries: false,
                    addAutomaticKeepAlives: false,
                    padding: EdgeInsets.symmetric(horizontal: pad),
                    itemExtent: widget.itemExtent,
                    itemCount: widget.frames.length,
                    itemBuilder: (_, i) => _Tick(
                      index: i,
                      width: widget.itemExtent,
                      label: i % labelStep == 0 ? _timeOf(i) : null,
                      labelColor: switch (_eraOf(i, nowIndex)) {
                        TimelineEra.past => eraColors.past,
                        TimelineEra.now => eraColors.now,
                        TimelineEra.future => eraColors.future,
                      },
                      colors: colors,
                      textStyle: theme.textTheme.labelSmall,
                    ),
                  ),
                ),
              );
            },
          ),
          // Fixed centre scrubber.
          IgnorePointer(
            child: Container(
              width: 2.5,
              height: 28,
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Which side of the present a frame sits on.
enum TimelineEra { past, now, future }

TimelineEra _eraOf(int index, int nowIndex) =>
    switch (index.compareTo(nowIndex)) {
      -1 => TimelineEra.past,
      0 => TimelineEra.now,
      _ => TimelineEra.future,
    };

/// The era colours, one pair per brightness so each reads on both themes.
///
/// The hues are fixed (not theme roles) because they are the semantics: 歷史
/// blue, 現在 green, 未來 purple — a dark surface gets the lighter shade of the
/// same hue, a light surface the deeper one.
///
/// Blue/green/purple is exactly the triple a deficient eye flattens, so each
/// literal is routed through `.vision` at its definition. That transform is not
/// a compile-time constant, hence getters rather than `const`.
Color get _pastLight => const Color(0xFF1565C0).vision;
Color get _pastDark => const Color(0xFF64B5F6).vision;
Color get _nowLight => const Color(0xFF2E7D32).vision;
Color get _nowDark => const Color(0xFF81C784).vision;
Color get _futureLight => const Color(0xFF7B1FA2).vision;
Color get _futureDark => const Color(0xFFBA68C8).vision;

Color _eraColor(TimelineEra era, Brightness brightness) => switch (era) {
  TimelineEra.past => brightness == Brightness.dark ? _pastDark : _pastLight,
  TimelineEra.now => brightness == Brightness.dark ? _nowDark : _nowLight,
  TimelineEra.future =>
    brightness == Brightness.dark ? _futureDark : _futureLight,
};

/// Which tick is under the scrubber, without rebuilding the ruler.
///
/// The list is the [child], so an index change updates this model and the
/// two ticks that gained or lost emphasis. Every other tick keeps the
/// element it was built with.
class _TickEmphasis extends StatelessWidget {
  const _TickEmphasis({required this.live, required this.child});

  final ValueListenable<int> live;
  final Widget child;

  /// Whether tick [index] is under the scrubber. [context] must be the tick's
  /// own: the one `itemBuilder` is handed belongs to the whole list, and a
  /// dependency registered there rebuilds every tick on each crossed frame.
  static bool of(BuildContext context, int index) {
    final model = InheritedModel.inheritFrom<_TickEmphasisModel>(
      context,
      aspect: index,
    );
    return model?.index == index;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: live,
      builder: (context, index, child) =>
          _TickEmphasisModel(index: index, child: child!),
      child: child,
    );
  }
}

class _TickEmphasisModel extends InheritedModel<int> {
  const _TickEmphasisModel({required this.index, required super.child});

  final int index;

  @override
  bool updateShouldNotify(_TickEmphasisModel oldWidget) =>
      index != oldWidget.index;

  @override
  bool updateShouldNotifyDependent(
    _TickEmphasisModel oldWidget,
    Set<int> dependencies,
  ) => dependencies.contains(index) || dependencies.contains(oldWidget.index);
}

/// One ruler tick — a mark plus an optional time [label] beneath it.
class _Tick extends StatelessWidget {
  const _Tick({
    required this.index,
    required this.width,
    required this.label,
    required this.labelColor,
    required this.colors,
    required this.textStyle,
  });

  final int index;
  final double width;
  final String? label;
  final Color labelColor;
  final ColorScheme colors;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final tickColor = _TickEmphasis.of(context, index)
        ? colors.primary
        : colors.outlineVariant;
    return SizedBox(
      width: width,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: label != null ? 1.5 : 1,
            height: label != null ? 16 : 10,
            color: tickColor,
          ),
          const SizedBox(height: AppSpacing.xs),
          // Reserve the label row on every tick so heights line up; the label
          // itself is allowed to overflow its slot and centre on the tick.
          SizedBox(
            height: 14,
            child: label == null
                ? null
                : OverflowBox(
                    maxWidth: double.infinity,
                    child: Text(
                      label!,
                      maxLines: 1,
                      softWrap: false,
                      style: textStyle?.copyWith(color: labelColor),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Scroll physics for the timeline ruler: caps a hard fling's speed and damps
/// it, so a fast swipe eases through the loop and slows to a stop instead of
/// blurring past. (The finger-drag itself is 1:1; this only shapes the fling.)
class _ScrubPhysics extends ClampingScrollPhysics {
  const _ScrubPhysics({super.parent});

  /// Peak fling speed (px/s) — a hard swipe is clamped to this.
  static const double _maxFlingVelocity = 2000;

  /// Fraction of the (capped) fling velocity actually used, so a fling sheds
  /// speed sooner and settles quickly.
  static const double _damping = 0.6;

  @override
  _ScrubPhysics applyTo(ScrollPhysics? ancestor) =>
      _ScrubPhysics(parent: buildParent(ancestor));

  @override
  double get maxFlingVelocity => _maxFlingVelocity;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final capped = velocity.clamp(-_maxFlingVelocity, _maxFlingVelocity);
    return super.createBallisticSimulation(position, capped * _damping);
  }
}
