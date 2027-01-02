/// The collapsible detail sheet for a station-value map layer: the tapped
/// station's current reading and its 24h / 7d trend chart.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/core/geo/geo_math.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/wind_speed.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:dpip/shared/widgets/sheet_extent.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
// intl 0.20 defines its own `TextDirection` class, which would shadow dart:ui's
// enum used by `TextPainter` — pull only `DateFormat` to keep them apart.
import 'package:intl/intl.dart' show DateFormat;

/// A trend series to plot: absolute Unix-second [times] aligned index-wise to
/// [values] (nullable — a gap is skipped in the line).
///
/// [directions] is set only for the wind layer (meteorological ° from which
/// the wind blows); the chart then draws direction ticks on the speed curve.
class TrendSeries {
  const TrendSeries({
    required this.times,
    required this.values,
    this.directions,
  });

  final List<int> times;
  final List<double?> values;

  /// Wind direction (°) per sample, index-aligned to [times], or null when the
  /// layer has no direction channel.
  final List<int?>? directions;
}

/// A horizontal reference guide across a trend chart — e.g. a cold-air
/// classification threshold on the Taipei temperature chart.
///
/// [value] is in the layer's unit. The Y axis fits the readings alone, so a
/// guide is drawn only when the normal chart range already includes it — it
/// never stretches the axis. The dashed line uses [color] when given (e.g. the
/// temperature ramp's colour at [value]) or the theme outline otherwise;
/// [label] is shown in a legend above the plot rather than on the line, so
/// nearby thresholds and long translations never collide with the curve.
@immutable
class TrendReferenceLine {
  const TrendReferenceLine({
    required this.value,
    required this.label,
    this.color,
  });

  final double value;
  final String label;
  final Color? color;
}

/// What [StationSheet] needs from a station-value layer; the layer implements it.
abstract interface class StationSheetSource {
  /// The selected station code, or null when none is tapped.
  ValueListenable<String?> get selection;

  /// Bumped on every tap that (re-)selects a station, so the sheet can re-pop
  /// even when the same station is tapped again after being collapsed.
  ValueListenable<int> get selectionRevision;

  /// The station's display name for [id].
  String stationName(String id);

  /// A subtitle (county · town) for [id], or null.
  String? stationSubtitle(String id);

  /// The current reading text for [id] (e.g. "27.8°C"), or null if unknown.
  String? reading(String id);

  /// An icon rendered beside [reading] (e.g. a rotated wind arrow tinted by the
  /// station's current speed), or null for layers without one.
  Widget? readingIcon(String id);

  /// The colour this station's value has on the map, or null when it has no
  /// reading. Shown as a small mark beside the name so the sheet is visibly the
  /// dot the user just tapped — identity carried by a mark, not by tinting text.
  Color? valueColor(String id);

  /// The layer's short title (e.g. "溫度"), for the sheet header.
  String title(BuildContext context);

  /// The value unit (e.g. "°C"), labelling the chart's Y axis.
  String get unit;

  /// Fixed Y-axis floor for the trend chart, or null to auto-fit the series.
  double? get chartMinY;

  /// Fixed Y-axis ceiling for the trend chart, or null to auto-fit the series.
  double? get chartMaxY;

  /// When true, the trend plot is a bar chart (rain accumulation); otherwise a
  /// line (temperature / humidity / …).
  bool get chartBars;

  /// Horizontal reference guides drawn across the trend chart for [id]
  /// (e.g. the cold-wave threshold on Taipei's temperature chart), in [unit].
  List<TrendReferenceLine> referenceLines(BuildContext context, String id);

  /// An optional localized note shown under the reference-line legend for
  /// [id], e.g. that threshold lines compare hourly readings while the
  /// official classification uses the daily minimum.
  String? referenceLineNote(BuildContext context, String id);

  /// The trend series for [id] over [range] (`24h` | `7d`).
  Future<Result<TrendSeries>> trend(String id, String range);

  /// Programmatically select [id] and bump [selectionRevision] so the sheet
  /// opens (e.g. a ranking-list handoff). No-op when the id is unknown after
  /// data has loaded; callers should wait for the layer's [render] first.
  void select(String id);

  /// Deselects — collapses the sheet fully.
  void close();
}

/// A draggable bottom sheet for a station-value layer.
///
/// Mechanics match [TyphoonPanel]: bottom-aligned, `expand: false` (map above
/// stays tappable), and a key remount to pop/collapse. Trend futures are cached
/// on this State so a remount does not re-hit the network or flash the chart.
///
/// At full height the sheet merges with the status-bar band: the grip hides,
/// top corners flush, and content clears the safe inset while the sheet colour
/// fills behind the system UI — one continuous panel, not a floating card.
class StationSheet extends StatefulWidget {
  const StationSheet({super.key, required this.source});

  final StationSheetSource source;

  /// Collapsed peek height — also used by the map scaffold when framing.
  static const double peekExtent = 0.14;
  static const double _rest = 0.42;
  static const double _expanded = 1.0;

  @override
  State<StationSheet> createState() => _StationSheetState();
}

class _StationSheetState extends State<StationSheet> {
  /// `stationId|range` → in-flight / completed trend fetch.
  final Map<String, Future<Result<TrendSeries>>> _trendCache = {};

  /// Live sheet fraction — chrome (grip / flush / status-bar fill) only.
  final ValueNotifier<double> _extent = ValueNotifier(StationSheet.peekExtent);

  /// Last selection we seeded [_extent] for — don't clobber a mid-drag extent
  /// on unrelated rebuilds.
  int? _seededRevision;
  String? _seededStationId;

  Future<Result<TrendSeries>> _trend(String id, String range) {
    final key = '$id|$range';
    return _trendCache.putIfAbsent(key, () => widget.source.trend(id, range));
  }

  void _invalidateTrend(String id, String range) {
    _trendCache.remove('$id|$range');
  }

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    return ValueListenableBuilder<int>(
      valueListenable: source.selectionRevision,
      builder: (context, revision, _) => ValueListenableBuilder<String?>(
        valueListenable: source.selection,
        builder: (context, stationId, _) {
          final selected = stationId != null;
          final initial = selected
              ? StationSheet._rest
              : StationSheet.peekExtent;
          // Key remount sets initialChildSize (typhoon pattern). Seed chrome
          // to match — DSS only notifies after the first drag.
          if (revision != _seededRevision || stationId != _seededStationId) {
            _seededRevision = revision;
            _seededStationId = stationId;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _extent.value = initial;
            });
          }
          return ExtentSheetChrome(
            extent: _extent,
            keyValue: selected ? 'sel-$revision' : 'peek',
            initial: initial,
            min: StationSheet.peekExtent,
            max: StationSheet._expanded,
            snapSizes: const [StationSheet._rest],
            content: (context, scrollController) => stationId == null
                ? _EmptyBody(
                    scrollController: scrollController,
                    extent: _extent,
                  )
                : _SheetBody(
                    source: source,
                    stationId: stationId,
                    scrollController: scrollController,
                    loadTrend: _trend,
                    invalidateTrend: _invalidateTrend,
                    extent: _extent,
                  ),
          );
        },
      ),
    );
  }
}

/// Peek: grab handle + "tap a station" hint.
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.scrollController, required this.extent});

  final ScrollController scrollController;
  final ValueListenable<double> extent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      controller: scrollController,
      // Scrollables inherit MediaQuery padding by default — that would shove a
      // status-bar-sized gap above the grip even with no SafeArea wrapper.
      padding: EdgeInsets.zero,
      children: [
        SheetGrip(extent: extent),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Row(
            children: [
              Icon(Icons.touch_app_outlined, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  l10n.stationSheetEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetBody extends StatefulWidget {
  const _SheetBody({
    required this.source,
    required this.stationId,
    required this.scrollController,
    required this.loadTrend,
    required this.invalidateTrend,
    required this.extent,
  });

  final StationSheetSource source;
  final String stationId;
  final ScrollController scrollController;
  final Future<Result<TrendSeries>> Function(String id, String range) loadTrend;
  final void Function(String id, String range) invalidateTrend;
  final ValueListenable<double> extent;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  String _range = '24h';
  int _attempt = 0;
  late Future<Result<TrendSeries>> _future = widget.loadTrend(
    widget.stationId,
    _range,
  );

  @override
  void didUpdateWidget(_SheetBody old) {
    super.didUpdateWidget(old);
    if (old.stationId != widget.stationId) _useCached();
  }

  void _useCached() => setState(() {
    _attempt++;
    _future = widget.loadTrend(widget.stationId, _range);
  });

  void _refetch() {
    widget.invalidateTrend(widget.stationId, _range);
    _useCached();
  }

  void _setRange(String range) {
    if (range == _range) return;
    setState(() {
      _range = range;
      _attempt++;
      _future = widget.loadTrend(widget.stationId, _range);
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.stationId;
    final reading = widget.source.reading(id);
    // ListView (not SliverFillRemaining): FillRemaining + AnimatedSize under a
    // resizing DSS marks parentData dirty mid-semantics flush and asserts in
    // debug. Chart height lerps with extent instead.
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.zero,
      children: [
        SheetGrip(extent: widget.extent),
        _StationHero(
          extent: widget.extent,
          name: widget.source.stationName(id),
          subtitle: widget.source.stationSubtitle(id),
          reading: reading,
          readingIcon: widget.source.readingIcon(id),
          valueColor: widget.source.valueColor(id),
          onClose: widget.source.close,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: _RangeToggle(range: _range, onChanged: _setRange),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: _ChartCard(
            child: _ExtentChartSlot(
              extent: widget.extent,
              child: FutureBuilder<Result<TrendSeries>>(
                key: ValueKey('${id}_$_range$_attempt'),
                future: _future,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LoadingView();
                  return snapshot.data!.when(
                    ok: (series) => _TrendChart(
                      series: series,
                      range: _range,
                      unit: widget.source.unit,
                      accent: widget.source.valueColor(id),
                      fixedMinY: widget.source.chartMinY,
                      fixedMaxY: widget.source.chartMaxY,
                      bars: widget.source.chartBars,
                      referenceLines: widget.source.referenceLines(context, id),
                      referenceNote: widget.source.referenceLineNote(
                        context,
                        id,
                      ),
                    ),
                    err: (failure) =>
                        ErrorView(detail: failure.message, onRetry: _refetch),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sizes the trend plot from sheet [extent] — compact at rest, tall when full
/// — without SliverFillRemaining (unsafe under DSS resize).
class _ExtentChartSlot extends StatelessWidget {
  const _ExtentChartSlot({required this.extent, required this.child});

  final ValueListenable<double> extent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return ValueListenableBuilder<double>(
      valueListenable: extent,
      child: child,
      builder: (context, e, child) {
        final t =
            ((e - StationSheet._rest) /
                    (StationSheet._expanded - StationSheet._rest))
                .clamp(0.0, 1.0);
        // Grow with the sheet, but leave room below — never fill leftover void.
        final compact = (screenH * 0.28).clamp(220.0, 300.0);
        final expanded = (screenH * 0.42).clamp(300.0, 420.0);
        final height = compact + (expanded - compact) * t;
        return SizedBox(height: height, child: child);
      },
    );
  }
}

/// Station name / reading that scale up when the sheet snaps flush — fills the
/// hero band so a full-height sheet doesn't look like a short card on a void.
class _StationHero extends StatefulWidget {
  const _StationHero({
    required this.extent,
    required this.name,
    required this.onClose,
    this.subtitle,
    this.reading,
    this.readingIcon,
    this.valueColor,
  });

  final ValueListenable<double> extent;
  final String name;
  final String? subtitle;
  final String? reading;
  final Widget? readingIcon;
  final Color? valueColor;
  final VoidCallback onClose;

  @override
  State<_StationHero> createState() => _StationHeroState();
}

class _StationHeroState extends State<_StationHero> with SheetExtentFlag {
  @override
  ValueListenable<double> get sheetExtent => widget.extent;

  @override
  bool sheetFlagFrom(double extent) => sheetExtentIsAtTop(extent);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expanded = sheetFlag;
    final nameStyle = expanded
        ? theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    final subStyle =
        (expanded ? theme.textTheme.bodyMedium : theme.textTheme.bodySmall)
            ?.copyWith(color: colors.onSurfaceVariant);
    final readingStyle = expanded
        ? theme.textTheme.displayMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
            height: 1,
          )
        : theme.textTheme.displaySmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
            height: 1,
          );
    final dotSize = expanded ? 14.0 : 10.0;

    // No AnimatedSize here — it + DSS resize trips semantics.parentDataDirty.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        expanded ? AppSpacing.md : 0,
        AppSpacing.sm,
        expanded ? AppSpacing.md : AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.valueColor case final dot?) ...[
                Padding(
                  padding: EdgeInsets.only(
                    top: expanded ? 8 : 5,
                    right: AppSpacing.sm,
                  ),
                  child: AnimatedContainer(
                    duration: AppMotion.medium,
                    curve: Curves.easeOutCubic,
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 2),
                    ),
                  ),
                ),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: AppMotion.medium,
                      curve: Curves.easeOutCubic,
                      style: nameStyle ?? const TextStyle(),
                      child: Text(widget.name),
                    ),
                    if (widget.subtitle case final sub?)
                      AnimatedDefaultTextStyle(
                        duration: AppMotion.medium,
                        curve: Curves.easeOutCubic,
                        style: subStyle ?? const TextStyle(),
                        child: Text(sub),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: l10n.commonClose,
                visualDensity: VisualDensity.compact,
                onPressed: widget.onClose,
              ),
            ],
          ),
          if (widget.reading case final reading?) ...[
            SizedBox(height: expanded ? AppSpacing.md : AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.readingIcon case final icon?) ...[
                  icon,
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: AppMotion.medium,
                    curve: Curves.easeOutCubic,
                    style: readingStyle ?? const TextStyle(),
                    child: Text(reading),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Soft inset panel that frames the trend plot so the curve reads as a card
/// content block rather than floating on the sheet.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: child,
      ),
    );
  }
}

/// A compact two-option range switch.
///
/// Sized to its labels rather than the full width: it is a minor control on a
/// sheet whose subject is the reading and its curve, and a full-bleed pill gave
/// it more visual weight than either.
class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.range, required this.onChanged});

  final String range;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppRadius.large,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _RangeChip(
              label: l10n.trendRange24h,
              selected: range == '24h',
              onTap: () => onChanged('24h'),
            ),
            _RangeChip(
              label: l10n.trendRange7d,
              selected: range == '7d',
              onTap: () => onChanged('7d'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: selected ? colors.surface : Colors.transparent,
      borderRadius: AppRadius.large,
      child: InkWell(
        borderRadius: AppRadius.large,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected ? colors.onSurface : colors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// The fl_chart plot of a [TrendSeries] over [range].
///
/// Default is a curved line. Rain uses [bars]. Wind series keep direction
/// **off** the curve: each bottom-axis tick is `arrow` over `time` (X-axis →
/// direction → clock), matching the map's blow-toward convention. Tooltip still
/// carries the exact ° reading.
class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.series,
    required this.range,
    required this.unit,
    this.accent,
    this.fixedMinY,
    this.fixedMaxY,
    this.bars = false,
    this.referenceLines = const [],
    this.referenceNote,
  });

  final TrendSeries series;
  final String range;
  final String unit;

  /// Station's map colour — tints the curve / bars so the sheet matches the
  /// tapped dot.
  final Color? accent;

  /// When set, pins the Y axis (humidity 0–100, wind/rain floor 0, …).
  final double? fixedMinY;
  final double? fixedMaxY;

  /// Rainfall uses bars (with a cumulative line overlaid); everything else
  /// uses a line.
  final bool bars;

  /// Horizontal reference guides (e.g. a cold-wave threshold), in [unit].
  final List<TrendReferenceLine> referenceLines;

  /// Optional explanation shown under the reference-line legend (e.g. the
  /// distinction between hourly comparison and daily-minimum classification).
  final String? referenceNote;

  /// The 7-day axis date. One instance: fl_chart asks `getTitlesWidget` for
  /// every tick on every layout, and each ask re-parsed this pattern into a
  /// fresh formatter. Numeric-only, so no locale symbol data is needed — the
  /// same reasoning as the timeline's `HH:mm` / `yyyy/MM/dd` statics.
  static final DateFormat _monthDay = DateFormat('M/d');

  /// A 24-hour rain bar's time in its tooltip — the sample's own minute.
  static final DateFormat _clock = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _buildChart(context, constraints.maxWidth),
    );
  }

  Widget _buildChart(BuildContext context, double maxWidth) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lineColor = accent ?? colors.primary;
    final isWind = series.directions != null;

    final spots = <FlSpot>[];
    // Spot index → sample index into times/values/directions (gaps skipped).
    final sampleAt = <int>[];
    final count = math.min(series.times.length, series.values.length);
    for (var i = 0; i < count; i++) {
      final value = series.values[i];
      if (value == null) continue;
      sampleAt.add(i);
      spots.add(FlSpot(series.times[i].toDouble(), value));
    }
    if (spots.isEmpty || (!bars && spots.length < 2)) {
      return Center(
        child: Text(
          l10n.trendNoData,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }

    // Hourly feed → snap labels onto a clock-friendly step (1/2/3/4/6… h).
    // The step must leave room for each label at the user's text size on the
    // chart's actual width: a fixed 12-tick target jammed "20時" labels
    // together on narrow phones, and at large text also outgrew the bottom
    // band. Measure the widest label shape and fit the tick count to it.
    const hourSec = 3600.0;
    final spanSec = (spots.last.x - spots.first.x).abs();
    final textScaler = MediaQuery.textScalerOf(context);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Size measureLabel(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final plotWidth = math.max(1.0, maxWidth - _chartYAxisReserved);
    final baseTargetTicks = range == '7d' ? 8 : (isWind ? 8 : 12);
    final hourSample = l10n.chartHourLabel(23);
    int fittedTicks(String sample) {
      final labelWidth = measureLabel(sample).width;
      final usable = math.max(1.0, plotWidth - AppSpacing.xs);
      final fit = (usable / (labelWidth + AppSpacing.sm)).floor();
      return math.max(2, math.min(baseTargetTicks, fit));
    }

    var targetTicks = fittedTicks(
      range == '7d' ? '12/31 $hourSample' : hourSample,
    );
    var labelStep = niceTimeLabelStepSec(spanSec, targetTicks: targetTicks);
    if (range == '7d' && labelStep >= 24 * hourSec) {
      // Date-only labels are shorter, so more of them fit once the step is on
      // whole days.
      targetTicks = fittedTicks('12/31');
      labelStep = niceTimeLabelStepSec(spanSec, targetTicks: targetTicks);
    }
    final gridStep = labelStep <= 4 * hourSec ? hourSec : labelStep / 2;
    // Domain = first→last sample so the curve spans the plot (no empty gutters
    // from snapping minX/maxX out past the data onto clock labels).
    final minX = spots.first.x;
    final maxX = spots.last.x == minX ? minX + labelStep : spots.last.x;
    // Label grid still snaps to clock hours; anchor independently of minX.
    final labelAnchor = _floorToStep(spots.first.x, labelStep);

    var dataMinY = spots.first.y, dataMaxY = spots.first.y;
    for (final s in spots) {
      if (s.y < dataMinY) dataMinY = s.y;
      if (s.y > dataMaxY) dataMaxY = s.y;
    }
    // Reference guides are not part of the data: the axis fits the readings
    // alone (a threshold shows only when the normal chart range already
    // includes it), so the curve is never flattened to make room for a guide.
    // Round the value axis onto a "nice" step and snap the bounds to it, so the
    // ticks land on 30 / 32 / 34 rather than wherever the data happened to stop.
    final axisLo = fixedMinY ?? dataMinY;
    final axisHi = fixedMaxY ?? dataMaxY;
    final yInterval = niceAxisStep((axisHi - axisLo).abs(), 8);
    final headroom = yInterval / 2;
    final minY =
        fixedMinY ??
        ((dataMinY - headroom) / yInterval).floorToDouble() * yInterval;
    var maxY =
        fixedMaxY ??
        ((dataMaxY + headroom) / yInterval).ceilToDouble() * yInterval;
    if (maxY <= minY) maxY = minY + yInterval;

    // Inclusive on both ends: a threshold sitting exactly on an axis bound is
    // still a readable reference and must be drawn. Out-of-range guides are
    // skipped (and omitted from the legend, which only names drawn lines).
    final visibleReferenceLines = [
      for (final line in referenceLines)
        if (line.value >= minY && line.value <= maxY) line,
    ];

    String timeLabel(double x) {
      final t = AppTime.taipei(
        DateTime.fromMillisecondsSinceEpoch(x.toInt() * 1000, isUtc: true),
      );
      final hourMark = l10n.chartHourLabel(t.hour);
      // Daily-or-wider: date only. Sub-daily 7d: date + hour. 24h: compact hour.
      if (labelStep >= 24 * hourSec) return _monthDay.format(t);
      if (range == '7d') {
        return t.hour == 0
            ? _monthDay.format(t)
            : '${_monthDay.format(t)} $hourMark';
      }
      return hourMark;
    }

    bool onLabelStep(double value) => _isOnStep(value, labelAnchor, labelStep);

    /// Sample index (into [series.values]/[directions]) nearest chart-x [x] —
    /// works across the per-bucket segment bars, whose `spotIndex` is relative
    /// to each segment's own list and so can't index back into the series.
    ///
    /// Spots are ordered by time, so this is a binary search — a 7 d series is
    /// ~170 points, and this runs for every axis tick and tooltip.
    int nearestSample(double x) {
      var lo = 0, hi = spots.length;
      while (lo < hi) {
        final mid = (lo + hi) >> 1;
        if (spots[mid].x < x) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      if (lo == 0) return sampleAt[0];
      if (lo == spots.length) return sampleAt[lo - 1];
      // Tie → the earlier index, matching the old scan's strict `<`.
      return (spots[lo].x - x).abs() < (x - spots[lo - 1].x).abs()
          ? sampleAt[lo]
          : sampleAt[lo - 1];
    }

    /// Nearest sample's meteorological "from" at chart-x [x] (for axis ticks).
    int? nearestDirection(double x) {
      final directions = series.directions;
      if (directions == null) return null;
      return directions[nearestSample(x)];
    }

    /// Nearest sample's wind speed at chart-x [x], or null when the series has
    /// no value there.
    double? nearestSpeed(double x) => series.values[nearestSample(x)];

    /// The ramp colour at chart-x [x] — used for the tooltip, so a tooltip over
    /// a strong reading is as coloured as the curve.
    Color speedColorAt(double x) =>
        isWind ? windSpeedColor(series.values[nearestSample(x)]!) : lineColor;

    // Bottom axis height follows the measured text: a fixed 22 px band
    // overflowed as soon as the clock labels were scaled up.
    final labelHeight = measureLabel(hourSample).height;
    final bottomReserved = isWind
        ? labelHeight + 20.0
        : labelHeight + AppSpacing.xs;

    FlTitlesData titles({
      required double titleMinX,
      required double titleMaxX,
      required double? Function(double value) labelX,
      double? bottomInterval,
    }) => FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: yInterval,
          // Wide enough for "1007.5" without soft-wrapping mid-number. Shared
          // with the cumulative line so both charts reserve the same gutter.
          reservedSize: _chartYAxisReserved,
          getTitlesWidget: (value, meta) {
            if (value <= minY || value >= maxY) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Text(
                _axisLabel(value, yInterval),
                textAlign: TextAlign.right,
                softWrap: false,
                maxLines: 1,
                overflow: TextOverflow.visible,
                style: labelStyle,
              ),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: bottomReserved,
          interval: bottomInterval ?? labelStep,
          getTitlesWidget: (value, meta) {
            final x = labelX(value);
            if (x == null ||
                x < titleMinX - 1 ||
                x > titleMaxX + 1 ||
                !onLabelStep(x)) {
              return const SizedBox.shrink();
            }
            final time = Text(
              timeLabel(x),
              softWrap: false,
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: labelStyle,
            );
            // fl_chart sizes each title to the tick slot; without
            // UnconstrainedBox, "20時" wraps to 20 / 時.
            if (!isWind) {
              return SideTitleWidget(
                meta: meta,
                space: AppSpacing.xs,
                child: UnconstrainedBox(child: time),
              );
            }
            final from = nearestDirection(x);
            final speed = nearestSpeed(x);
            final Widget arrow;
            if (from != null && speed != null) {
              arrow = Transform.rotate(
                angle: degToRad(from + 180),
                child: WindArrowIcon(size: 12, color: windSpeedColor(speed)),
              );
            } else {
              // Matches the arrow box height (glyph + outline) so the clock
              // labels stay aligned whether or not this tick has an arrow.
              arrow = const SizedBox(height: 16);
            }
            return SideTitleWidget(
              meta: meta,
              space: 2,
              child: UnconstrainedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [arrow, const SizedBox(height: 2), time],
                ),
              ),
            );
          },
        ),
      ),
    );

    if (bars) {
      // Slot-based thin rods (bar width is a pixel width — the dense 10-min
      // rain series stays readable as thin rods), but on a linear time x-axis
      // so the 累計 line overlaid above lands on the same seconds.
      final barWidth = spots.length > 100
          ? 1.5
          : spots.length > 48
          ? 2.5
          : spots.length > 24
          ? 4.0
          : 6.0;
      final groups = [
        for (var i = 0; i < spots.length; i++)
          BarChartGroupData(
            x: spots[i].x.toInt(),
            barRods: [
              BarChartRodData(
                toY: spots[i].y,
                width: barWidth,
                color: lineColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(2),
                ),
              ),
            ],
          ),
      ];
      // Running total (mm) at each bar — the overlaid 累計 curve, and the extra
      // line in the bar tooltip. Each hour of rain counted once; see
      // [rainRunningTotals].
      final cumulative = rainRunningTotals(spots);
      final cumulativeColor = colors.tertiary;
      final cumulativeMax = cumulative.isEmpty ? 0.0 : cumulative.last;

      // The 累計 legend sits above the plot — the curve's endpoint would
      // otherwise need a touch to read. The plot is the bars plus the line.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: cumulativeColor,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  l10n.trendCumulativeTotal(cumulativeMax.toStringAsFixed(1)),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: cumulativeColor,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            // BarChart has no linear x-axis — `BarChartData.minX/maxX` are
            // hardcoded to 0/1 and bars are laid out on pixel slots, so the
            // cumulative line must reproduce those slots (not sample time) to
            // sit on each bar. The canvas width drops the title reservations,
            // matching fl_chart's own `calculateGroupsX`.
            child: LayoutBuilder(
              builder: (context, constraints) {
                // BarChart's canvas drops the left Y-axis reservation
                // (44 px — fl_chart's totalReservedSize; hidden sides reserve
                // nothing because showSideTitles needs showTitles), so the
                // cumulative line measures the same canvas width.
                final plotWidth = constraints.maxWidth - _chartYAxisReserved;
                return Stack(
                  children: [
                    BarChart(
                      BarChartData(
                        minY: minY,
                        maxY: maxY,
                        alignment: BarChartAlignment.spaceBetween,
                        groupsSpace: 0,
                        barGroups: groups,
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: yInterval,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: colors.outlineVariant.withValues(alpha: 0.4),
                            strokeWidth: 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: titles(
                          titleMinX: minX,
                          titleMaxX: maxX,
                          bottomInterval: labelStep,
                          labelX: (value) => value,
                        ),
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (_) => colors.surfaceContainerHigh,
                            tooltipBorderRadius: AppRadius.small,
                            tooltipPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            tooltipMargin: AppSpacing.sm,
                            maxContentWidth: 168,
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final inRange =
                                  groupIndex >= 0 && groupIndex < spots.length;
                              return rainBarTooltipItem(
                                value: rod.toY,
                                x: inRange ? spots[groupIndex].x : 0.0,
                                runningTotal: inRange
                                    ? cumulative[groupIndex]
                                    : null,
                                range: range,
                                unit: unit,
                                l10n: l10n,
                                valueColor: lineColor,
                                totalColor: cumulativeColor,
                                colors: colors,
                                textTheme: theme.textTheme,
                              );
                            },
                          ),
                        ),
                      ),
                      duration: Duration.zero,
                    ),
                    // The 累計 line: same axis domain and widget size as the bars, so its
                    // linear pixel mapping lands on the bar slots. Its own scale runs
                    // 0 → total across the plot height (the running total is unrelated to
                    // per-interval mm, so the line isn't comparable bar-by-bar). Touch is
                    // disabled — the bar tooltip already reports the cumulative.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: LineChart(
                          LineChartData(
                            // Same pixel domain as the bar chart's canvas: x is a
                            // bar-slot centre, so the line lands on the bars.
                            minX: 0,
                            maxX: plotWidth,
                            minY: 0,
                            maxY: cumulativeMax <= 0 ? 1 : cumulativeMax,
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (var i = 0; i < spots.length; i++)
                                    FlSpot(
                                      barSlotCenterX(
                                        i,
                                        spots.length,
                                        barWidth,
                                        plotWidth,
                                      ),
                                      cumulative[i],
                                    ),
                                ],
                                isCurved: true,
                                preventCurveOverShooting: true,
                                color: cumulativeColor,
                                barWidth: 2,
                                isStrokeCapRound: true,
                                isStrokeJoinRound: true,
                                dotData: FlDotData(
                                  checkToShowDot: (spot, bar) =>
                                      spot == bar.spots.last,
                                  getDotPainter: (spot, percent, bar, index) =>
                                      FlDotCirclePainter(
                                        radius: 3.5,
                                        color: cumulativeColor,
                                        strokeColor: colors.surface,
                                        strokeWidth: 1.5,
                                      ),
                                ),
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      cumulativeColor.withValues(alpha: 0.14),
                                      cumulativeColor.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            gridData: const FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            // Reserve the same title space as the bar chart so both
                            // canvases — and every bar slot — line up. Ticks are
                            // blank: the bar chart owns the axes.
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: _chartYAxisReserved,
                                  getTitlesWidget: (_, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: bottomReserved,
                                  getTitlesWidget: (_, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            lineTouchData: const LineTouchData(enabled: false),
                          ),
                          duration: Duration.zero,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    }

    // Wind: the speed curve is drawn in per-bucket runs (white → pink, the same
    // ramp as the map arrows), so crossing a threshold visibly changes colour —
    // one colour for the whole line hides how strong the wind is.
    final windSegments = isWind ? _windSegments(spots, sampleAt, series) : null;
    LineChartBarData lineBar(List<FlSpot> barSpots, Color color) {
      final isWholeSeries = identical(barSpots, spots);
      final isSeriesEnd =
          windSegments != null &&
          barSpots.isNotEmpty &&
          identical(barSpots.last, spots.last);
      return LineChartBarData(
        spots: barSpots,
        isCurved: true,
        preventCurveOverShooting: true,
        color: color,
        barWidth: 2.5,
        isStrokeCapRound: true,
        isStrokeJoinRound: true,
        shadow: Shadow(
          color: color.withValues(alpha: 0.28),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
        // End marker for the whole series only — a per-segment marker would
        // dot every threshold crossing.
        dotData: FlDotData(
          checkToShowDot: (spot, bar) =>
              (isWholeSeries || isSeriesEnd) && spot == bar.spots.last,
          getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
            radius: 4.5,
            color: color,
            strokeColor: colors.surface,
            strokeWidth: 2,
          ),
        ),
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0.02),
            ],
          ),
        ),
      );
    }

    final chart = LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        lineBarsData: [
          if (windSegments != null)
            for (final segment in windSegments)
              lineBar(segment.spots, segment.color)
          else
            lineBar(spots, lineColor),
        ],
        gridData: FlGridData(
          drawVerticalLine: true,
          // Hourly grid (data cadence); labels may be every N hours.
          verticalInterval: gridStep,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: colors.outlineVariant.withValues(alpha: 0.4),
            strokeWidth: 1,
          ),
          getDrawingVerticalLine: (value) {
            // Emphasise labelled hours so the fine grid doesn't compete.
            final labelled = onLabelStep(value);
            return FlLine(
              color: colors.outlineVariant.withValues(
                alpha: labelled ? 0.35 : 0.14,
              ),
              strokeWidth: 1,
            );
          },
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            for (final line in visibleReferenceLines)
              HorizontalLine(
                y: line.value,
                color: line.color ?? colors.outline,
                // Slightly heavier than the 1 px grid so the pale ramp colours
                // stay visible on light surfaces.
                strokeWidth: 1.8,
                dashArray: const [4, 4],
                // Labels belong to the legend above the plot; pin the in-chart
                // label off so an fl_chart default change cannot duplicate it.
                label: HorizontalLineLabel(show: false),
              ),
          ],
        ),
        titlesData: titles(
          titleMinX: minX,
          titleMaxX: maxX,
          labelX: (value) => value,
        ),
        lineTouchData: LineTouchData(
          getTouchedSpotIndicator: (bar, indices) => [
            for (final _ in indices)
              TouchedSpotIndicatorData(
                FlLine(
                  color: (bar.color ?? lineColor).withValues(alpha: 0.35),
                  strokeWidth: 1,
                  dashArray: const [4, 3],
                ),
                FlDotData(
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                        radius: 5,
                        color: bar.color ?? lineColor,
                        strokeColor: colors.surface,
                        strokeWidth: 2,
                      ),
                ),
              ),
          ],
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceContainerHigh,
            tooltipBorderRadius: AppRadius.small,
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            tooltipMargin: AppSpacing.sm,
            maxContentWidth: 168,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            tooltipBorder: BorderSide(
              color: lineColor.withValues(alpha: 0.55),
              width: 1,
            ),
            getTooltipItems: (touched) => windTooltipItems(
              touched: touched,
              unit: unit,
              timeLabel: timeLabel,
              directionAt: nearestDirection,
              accentAt: speedColorAt,
              colors: colors,
              textTheme: theme.textTheme,
            ),
          ),
        ),
      ),
      // No tween on rebuild — a mid-drag remount used to re-animate the curve
      // and read as pull-to-refresh. Data swaps still replace spots instantly.
      duration: Duration.zero,
    );

    if (visibleReferenceLines.isEmpty) return chart;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final line in visibleReferenceLines)
                    _ReferenceLegendItem(
                      key: ValueKey('trend-reference-${line.value}'),
                      label: line.label,
                      color: line.color ?? colors.outline,
                    ),
                ],
              ),
              if (referenceNote case final note?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  note,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(child: chart),
      ],
    );
  }
}

/// One entry in the reference-line legend above the plot: a short dash swatch
/// in the guide's colour followed by its label. A [Wrap] lets long translations
/// and larger text scales flow onto new rows instead of overlapping the curve
/// or each other.
class _ReferenceLegendItem extends StatelessWidget {
  const _ReferenceLegendItem({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const swatchWidth = 18.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Size the item to its content so Wrap can pack several on one row;
        // only an over-long label is capped to the available width and wraps
        // inside its own item (a Flexible in the Row would make every item
        // take the whole Wrap width).
        final labelMaxWidth = constraints.hasBoundedWidth
            ? math.max(0.0, constraints.maxWidth - swatchWidth - AppSpacing.sm)
            : double.infinity;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: swatchWidth,
              height: 2.5,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: labelMaxWidth),
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Splits [spots] into contiguous same-bucket runs of the wind ramp, so the
/// chart can draw each run in its bucket colour.
///
/// Each run after the first starts at the previous run's last spot (a shared
/// endpoint), so the curve never gaps at a threshold crossing — the shared
/// point renders in the new bucket's colour, which reads as the step happening
/// exactly there. A leading run shorter than two spots is dropped: the next
/// run already draws it (it starts at that spot), and fl_chart can't stroke a
/// one-point bar.
List<({List<FlSpot> spots, Color color})> _windSegments(
  List<FlSpot> spots,
  List<int> sampleAt,
  TrendSeries series,
) {
  final buckets = [
    for (final i in sampleAt) windSpeedBucket(series.values[i]!),
  ];
  final segments = <({List<FlSpot> spots, Color color})>[];
  var start = 0;
  while (start < spots.length) {
    final bucket = buckets[start];
    var end = start + 1;
    while (end < spots.length && buckets[end] == bucket) {
      end++;
    }
    final from = segments.isEmpty ? start : start - 1;
    final run = [for (var i = from; i < end; i++) spots[i]];
    if (run.length >= 2) {
      segments.add((spots: run, color: windBuckets[bucket].$2));
    }
    start = end;
  }
  return segments;
}

/// Builds the wind-chart tooltip items for [touched].
///
/// fl_chart hard-requires **one item per touched spot** (`drawTouchTooltip`
/// throws on a length mismatch). The wind curve is drawn as per-bucket segment
/// bars that share their boundary spots, so a single touch near a threshold
/// crossing can land on two bars at the same x — every item must be returned,
/// and the duplicates (same value, same time) render perfectly overlapping, so
/// a boundary touch still reads as a single card. Do **not** dedupe here.
@visibleForTesting
List<LineTooltipItem> windTooltipItems({
  required List<LineBarSpot> touched,
  required String unit,
  required String Function(double x) timeLabel,
  required int? Function(double x) directionAt,
  required Color Function(double x) accentAt,
  required ColorScheme colors,
  required TextTheme textTheme,
}) {
  return [
    for (final spot in touched)
      _tooltipItem(
        spot: spot,
        unit: unit,
        time: timeLabel(spot.x),
        direction: directionAt(spot.x),
        colors: colors,
        textTheme: textTheme,
        accent: accentAt(spot.x),
      ),
  ];
}

/// Chart touch tooltip: value emphasized, meta (direction / time) muted.
LineTooltipItem _tooltipItem({
  required FlSpot spot,
  required String unit,
  required String time,
  required int? direction,
  required ColorScheme colors,
  required TextTheme textTheme,
  required Color accent,
}) {
  final valueStyle = textTheme.titleSmall!.copyWith(
    color: accent,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.1,
  );
  final metaStyle = textTheme.labelSmall!.copyWith(
    color: colors.onSurfaceVariant,
    height: 1.4,
  );
  return LineTooltipItem(
    '${spot.y.toStringAsFixed(1)} $unit',
    valueStyle,
    textAlign: TextAlign.start,
    children: [
      if (direction != null)
        TextSpan(
          text: '\n${_compassLabel(direction)} · $direction°',
          style: metaStyle,
        ),
      TextSpan(text: '\n$time', style: metaStyle),
    ],
  );
}

/// 8-point compass label for a meteorological "from" bearing.
String _compassLabel(int fromDegrees) {
  const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  return labels[((fromDegrees % 360) / 45).round() % 8];
}

/// Floors [x] onto a multiple of [step] (Unix-second axis helpers).
double _floorToStep(double x, double step) => (x / step).floorToDouble() * step;

/// Whether [value] sits on `origin + n·step` within 1 s (float-safe).
bool _isOnStep(double value, double origin, double step) {
  final n = ((value - origin) / step).round();
  return (value - (origin + n * step)).abs() < 1;
}

/// Clock-friendly hour steps (divide a day cleanly, then multi-day).
const _niceTimeHours = [1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 24.0, 48.0, 72.0];

/// A label interval in **seconds** for a time axis spanning [spanSec], aiming
/// for about [targetTicks] labels. Picks the smallest hour step in
/// [_niceTimeHours] that is ≥ the rough spacing — so a 24 h series with
/// target 12 lands on 2 h ticks, not every hour.
double niceTimeLabelStepSec(double spanSec, {int targetTicks = 12}) {
  if (!spanSec.isFinite || spanSec <= 0) return 3600;
  final roughHours = (spanSec / 3600) / math.max(targetTicks, 1);
  for (final hours in _niceTimeHours) {
    if (hours >= roughHours) return hours * 3600;
  }
  return _niceTimeHours.last * 3600;
}

/// A "nice" axis step (1, 2, 5 × a power of ten) that splits [span] into roughly
/// [targetTicks] intervals. Public so the tick maths is unit-testable.
///
/// Axis ticks have to sit on numbers a reader can subtract in their head: with an
/// arbitrary step the gaps between labels are unequal, and the eye reads slope
/// from spacing, so an uneven axis quietly misrepresents the curve.
double niceAxisStep(double span, int targetTicks) {
  if (!span.isFinite || span <= 0) return 1;
  final rough = span / targetTicks;
  final magnitude = math
      .pow(10, (math.log(rough) / math.ln10).floor())
      .toDouble();
  final normalised = rough / magnitude;
  final step = normalised <= 1
      ? 1.0
      : normalised <= 2
      ? 2.0
      : normalised <= 5
      ? 5.0
      : 10.0;
  return step * magnitude;
}

/// An axis value printed with just enough decimals for its [step], so a 0.5
/// step doesn't collapse to two identical labels. Trailing `.0` is dropped so
/// "1007.0" stays "1007" and fits the left gutter.
String _axisLabel(double value, double step) {
  if (step >= 1) return value.toStringAsFixed(0);
  return trimTrailingZero(value);
}

/// fl_chart reserves a shown side's `reservedSize` as canvas margin
/// (`AxisTitles.totalReservedSize` — `showSideTitles` needs `showTitles`, and
/// `showAxisTitles` needs an `axisNameWidget`, neither of which we use). The
/// rain bar chart shows the Y-axis ([_chartYAxisReserved]) and the bottom
/// clock; hidden sides reserve nothing. The cumulative line overlaid on the
/// bars must reserve the same so the two canvases — and therefore every bar
/// slot — line up pixel-for-pixel.
const double _chartYAxisReserved = 44;

/// fl_chart's `BarChartAlignment.spaceBetween` bar-slot centre, relative to the
/// bar chart's canvas width [plotWidth] (full width minus title reservations).
/// BarChart positions bars by pixel slots, not by their x value, so the
/// cumulative line reproduces the same slots instead of using sample time —
/// with a gap in the samples (a null hour) time and slots would diverge.
/// Public so a test can pin it to fl_chart's own `calculateGroupsX`.
double barSlotCenterX(int index, int count, double barWidth, double plotWidth) {
  if (count <= 1) return barWidth / 2;
  final eachSpace = (plotWidth - count * barWidth) / (count - 1);
  return barWidth / 2 + index * (barWidth + eachSpace);
}

/// The running rain total (mm) at each bar of a station's rain trend, with
/// every stretch of rain counted once.
///
/// Each sample is the rain of the 60 minutes before its time. The 24-hour
/// range has one every 10 minutes — about 143, the odd one missing — so every
/// 10 minutes of rain is in six bars, and adding every bar counted each shower
/// about six times: at C1SA50 on 2026-11-28 the bars added up to 53 mm against
/// CWA's own 24-hour total of 9.5 mm. The 7-day range has one sample an hour,
/// on the hour.
///
/// So only samples at least an hour apart are added, walking back from the
/// newest: it is counted, then the latest sample at or before an hour before
/// the last one counted, until the samples run out. The counted hours never
/// overlap, and the newest ends where the series does. Adding the last sample
/// of each clock hour instead went wrong at both ends whenever the newest
/// sample was not at :50: it overlapped the previous clock hour's :50 sample
/// by up to 50 minutes, and the oldest clock hour, cut short by the series'
/// start, still added its :50 sample, which could hold rain from before the
/// 24 hours.
///
/// With no sample missing, a series reaching back between 23 and 24 hours —
/// as the 24-hour range's does — gives exactly the 24 hours up to the newest
/// sample, CWA's own 24-hour figure; on 2026-11-28 it matched CWA at 20 of the
/// 25 wettest stations, and the other five were missing samples. When the
/// sample an hour back is missing, the latest one before it stands in: the
/// minutes between go uncounted, and every older hour shifts that much
/// earlier, so the oldest can reach as far back past the 24 hours. Nothing is
/// ever counted twice. The 7-day range's samples are already an hour apart,
/// so every one is added, as before. Only differences between times are used,
/// so the time zone plays no part.
///
/// A counted bar's total includes itself; any other bar carries the total of
/// the last counted bar at or before it, or 0 before the first. The newest bar
/// is always counted, so the last total — the legend — is the whole series'.
/// [spots] are in time order, `x` in Unix seconds.
@visibleForTesting
List<double> rainRunningTotals(List<FlSpot> spots) {
  const hourSec = 3600;
  final counted = List.filled(spots.length, false);
  for (var i = spots.length - 1; i >= 0;) {
    counted[i] = true;
    final edge = spots[i].x - hourSec;
    do {
      i--;
    } while (i >= 0 && spots[i].x > edge);
  }
  final totals = <double>[];
  var total = 0.0;
  for (var i = 0; i < spots.length; i++) {
    if (counted[i]) total += spots[i].y;
    totals.add(total);
  }
  return totals;
}

/// A rain bar's tooltip: its value, which hour of rain that is, the running
/// total there ([rainRunningTotals]; null leaves the line out), and its time.
///
/// Every bar is the rain of the hour before its reading, so the tooltip has to
/// say which hour. A 24-hour bar is a 10-minute reading: its time is given to
/// the minute, and the rain is that of the hour up to it. A 7-day bar is the
/// server's hourly value, the last 10-minute reading of the clock hour it is
/// drawn at — about 13:50–14:50 for 14:00, not 13:00–14:00 — and the series
/// carries only the hour, so it says so instead of naming a minute it does not
/// have. Times are Taipei wall clock, as on the axis.
@visibleForTesting
BarTooltipItem rainBarTooltipItem({
  required double value,
  required double x,
  required double? runningTotal,
  required String range,
  required String unit,
  required AppLocalizations l10n,
  required Color valueColor,
  required Color totalColor,
  required ColorScheme colors,
  required TextTheme textTheme,
}) {
  final t = AppTime.taipei(
    DateTime.fromMillisecondsSinceEpoch(x.toInt() * 1000, isUtc: true),
  );
  final hourly = range == '7d';
  final meta = textTheme.labelSmall?.copyWith(
    color: colors.onSurfaceVariant,
    height: 1.4,
  );
  return BarTooltipItem(
    '${value.toStringAsFixed(1)} $unit',
    textTheme.titleSmall!.copyWith(
      color: valueColor,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    textAlign: TextAlign.start,
    children: [
      TextSpan(
        text:
            '\n${hourly ? l10n.trendRainHourLastReading : l10n.trendRainPastHour}',
        style: meta,
      ),
      if (runningTotal != null)
        TextSpan(
          text:
              '\n${l10n.trendCumulativeTotal(runningTotal.toStringAsFixed(1))}',
          style: textTheme.labelSmall?.copyWith(
            color: totalColor,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      TextSpan(
        text: hourly
            ? '\n${_TrendChart._monthDay.format(t)} ${l10n.chartHourLabel(t.hour)}'
            : '\n${_TrendChart._clock.format(t)}',
        style: meta,
      ),
    ],
  );
}
