/// Home-sheet card: next-hour per-minute precipitation as a bar chart.
library;

import 'dart:math' as math;

import 'package:dpip/features/home/presentation/weather_sky_host.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:weather_sky/weather_sky.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
// intl 0.20 defines its own `TextDirection` class, which would shadow dart:ui's
// enum used by `TextPainter` — pull only `DateFormat` to keep them apart.
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

/// Bar chart of the coming hour's rain (one rod per minute). Y has no mm labels;
/// the bottom axis shows a few clock ticks.
///
/// Reads the live trend from [HomeWeatherController] (which follows the
/// selected township). The title carries the data's update time — the server's
/// `start` stamp as Taipei wall clock. While no data is available the chart
/// area is a grey pane: a spinner during the first fetch, an error + retry row
/// on failure — never a fabricated chart.
class HomeRainTrendSection extends StatelessWidget {
  const HomeRainTrendSection({
    super.key,
    this.reveal = 0,
    this.trend,
    this.summary,
    this.summarySource,
    this.summaryMinute = 0,
    this.rain = 0,
    this.rainOpacity,
    this.rainActive = true,
    this.sky,
    this.weatherMode = WeatherMode.auto,
  });

  /// Weather-backdrop reveal (0→1) — glass + lightened foregrounds.
  final double reveal;

  /// Live trend override (widget tests); null → the controller's own data.
  final RainHourTrend? trend;

  /// Precomputed reading for the resolved trend, supplied by [HomeContent] so
  /// the immutable 60-minute series is not reduced again on every scroll frame.
  final RainHourTrendSummary? summary;
  final RainHourTrend? summarySource;
  final int summaryMinute;

  /// The sky colour the card tints itself from — `SkyLutCache.cardAmbient`, or
  /// null when no backdrop is running. The card is a film of the sky, so
  /// without one there is nothing for it to be a film *of* and it falls back
  /// to an opaque plate.
  final Color? sky;

  /// Backdrop sky mode — decides whether card ink goes dark or white as the
  /// card dissolves into the sky.
  final WeatherMode weatherMode;

  /// How hard it is raining *on this card* (0→1): droplets clinging to its face
  /// and water splashing off its top edge. 0 leaves the card untouched.
  final double rain;

  /// Opacity of the card's rain effect, defaulting to [reveal]. Passed
  /// separately when the list scrolls so the water fades out while the card
  /// keeps its sky-adaptive palette.
  final double? rainOpacity;

  /// Whether that rain animates. False holds the water where it is — the
  /// sheet's list has come to rest scrolled, with the sky frozen behind it.
  final bool rainActive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      sky: sky,
      weatherMode: weatherMode,
    );
    final foreground = palette.foreground;
    final secondary = palette.secondary;
    final accent = palette.accent;
    final cardColor = palette.cardFill;
    final cardBorder = palette.cardBorder;

    final controller = context.read<HomeWeatherController>();
    final controllerTrend = context
        .select<HomeWeatherController, RainHourTrend?>(
          (value) => value.hourTrend,
        );
    final loading = context.select<HomeWeatherController, bool>(
      (value) => value.loading,
    );
    final failure = context.select<HomeWeatherController, Failure?>(
      (value) => value.hourTrendFailure,
    );
    final data = trend ?? controllerTrend;
    // During an area slide the outgoing panel still holds the last
    // summary, but the chart and the header already follow the new area.
    final sameSource = data != null && identical(data, summarySource);
    final elapsed = sameSource ? summaryMinute : data?.elapsedMinutes ?? 0;
    final resolvedSummary = sameSource ? summary : data?.summaryAt(elapsed);

    // An empty `[]` response (or an all-zero series) means no rain this hour —
    // the card has nothing to chart, so it disappears. The hero block's bottom
    // card slot is taken over by the compact 24h forecast instead (see
    // `HomeContent`); this guard keeps the section a no-op wherever else it is
    // placed with a dry trend.
    if (resolvedSummary?.grade == RainHourTrendGrade.none) {
      return const SizedBox.shrink();
    }

    final Widget body;
    if (data != null) {
      body = _Chart(
        data: data,
        elapsedMinutes: elapsed,
        barColor: accent,
        secondary: secondary,
      );
    } else {
      body = _NoData(
        loading: loading,
        failure: failure,
        secondary: secondary,
        accent: accent,
        fill: palette.cardInnerFill,
        onRetry: controller.refresh,
      );
    }

    // The one-line reading under the title — intensity and whether the rain
    // keeps up through the hour. Nothing for an all-dry hour.
    String? subtitle;
    if (resolvedSummary != null) {
      final s = resolvedSummary;
      subtitle = switch (s.grade) {
        RainHourTrendGrade.none => null,
        RainHourTrendGrade.scattered => l10n.homeRainTrendScattered,
        RainHourTrendGrade.light =>
          s.sustained
              ? l10n.homeRainTrendLightSustained
              : l10n.homeRainTrendLightStopping(s.stopInMinutes!),
        RainHourTrendGrade.heavy =>
          s.sustained
              ? l10n.homeRainTrendHeavySustained
              : l10n.homeRainTrendHeavyStopping(s.stopInMinutes!),
      };
    }

    return RainOnCard(
      host: weatherSkyHost,
      intensity: rain,
      // The backdrop reveal is the scene alpha: the effect fades in with the
      // sky and runs at full strength once the sheet is up.
      opacity: rainOpacity ?? reveal,
      active: rainActive,
      cornerRadius: AppRadius.lg,
      // What the water along the top edge lies on. Without it the film is
      // lit by the sky alone and reads as a dark line on a light card.
      surface: cardColor,
      // glass defaults to true: the face gets the refracting droplets, same
      // as every other card — gated off automatically once the card's own
      // position gate closes, on its way up past the fold.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: AppRadius.large,
          border: Border.all(color: cardBorder, width: 0.8),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Keep the reading time and retry action reachable when the
              // localized heading no longer fits beside them at large scales.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.water_drop_outlined,
                        size: 16,
                        color: Color.lerp(secondary, accent, reveal),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          l10n.homeRainTrendTitle,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (data != null && failure != null)
                    TextButton(
                      onPressed: loading ? null : controller.refresh,
                      style: TextButton.styleFrom(foregroundColor: accent),
                      child: Text(l10n.commonRetry),
                    ),
                  if (data != null)
                    Text(
                      l10n.homeRainTrendUpdated(_updatedClock(data)),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: secondary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Text(
                  subtitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              body,
            ],
          ),
        ),
      ),
    );
  }

  /// Taipei wall-clock `HH:mm` of the trend's server `start` stamp — the
  /// data's own moment, so it stays honest even if the fetch was a while ago.
  static String _updatedClock(RainHourTrend data) {
    final taipei = AppTime.taipei(data.startUtc);
    return _clockFormat.format(taipei);
  }

  static final DateFormat _clockFormat = DateFormat('HH:mm');
}

/// The empty pane reserves the chart height and grows for large retry labels.
class _NoData extends StatelessWidget {
  const _NoData({
    required this.loading,
    required this.failure,
    required this.secondary,
    required this.accent,
    required this.fill,
    required this.onRetry,
  });

  final bool loading;
  final Failure? failure;
  final Color secondary;
  final Color accent;
  final Color fill;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget child;
    if (loading) {
      child = InlineLoading(color: secondary);
    } else if (failure != null) {
      child = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            AppLocalizations.of(context).homeForecastEmpty,
            style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: accent),
            child: Text(AppLocalizations.of(context).commonRetry),
          ),
        ],
      );
    } else {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 22, color: secondary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppLocalizations.of(context).homeRainTrendNoData,
            style: theme.textTheme.labelMedium?.copyWith(color: secondary),
          ),
        ],
      );
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadius.medium),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Center(child: child),
    );
  }
}

/// The trend's bar chart: one rod per minute, no mm / numeric Y labels — height
/// alone carries intensity; the bottom axis labels minutes from now.
///
/// Stateful so the chart object is only rebuilt when an input actually
/// changes: the sheet's scroll tick rebuilds this subtree every frame, and
/// fl_chart re-lays-out the whole 60-rod set on every build even when the data
/// is identical.
class _Chart extends StatefulWidget {
  const _Chart({
    required this.data,
    required this.elapsedMinutes,
    required this.barColor,
    required this.secondary,
  });

  /// Fixed Y ceiling in mm — the API can forecast above this, so each bar is
  /// clamped at [_maxMm]. The scale's top gridline is excluded by fl_chart's
  /// `maxIncluded: false`, so the ceiling is one interval above the last guide
  /// (35) to keep the 30 mm line visible.
  static const double _maxMm = 35;

  /// X-axis ticks, minutes from [RainHourTrend.startSecond].
  static const List<int> _ticks = [0, 10, 20, 30, 40, 50];

  /// Chart height and the plot band it leaves for the X-axis labels (the chart
  /// reserves `_titleBand` px of its height for bottom titles). The hatch
  /// overlay covers only the plot band so it never bleeds under the labels.
  static const double _chartHeight = 120;
  static const double _titleBand = 22;
  static const double _plotBand = _chartHeight - _titleBand;

  /// Pixels the label occupies, so the tick can be re-centred on its axis.
  /// Memoised — the labels are a handful of fixed strings laid out at a fixed
  /// font size, and this ran 6× per scroll tick.
  static final Map<String, double> _labelWidths = {};

  static double _textWidth(String text, TextStyle? style) {
    final key = '$text|${style?.fontSize ?? 0}';
    return _labelWidths.putIfAbsent(key, () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      return painter.width;
    });
  }

  final RainHourTrend data;

  /// Whole-minute offset from [RainHourTrend.startUtc]. Every chart decision
  /// uses this integer; retaining the sub-minute instant only defeated the
  /// chart cache while producing the exact same bars.
  final int elapsedMinutes;

  final Color barColor;
  final Color secondary;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  late Widget _chart = _build();

  @override
  void didUpdateWidget(covariant _Chart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data ||
        oldWidget.elapsedMinutes != widget.elapsedMinutes ||
        oldWidget.barColor != widget.barColor ||
        oldWidget.secondary != widget.secondary) {
      _chart = _build();
    }
  }

  @override
  Widget build(BuildContext context) => _chart;

  Widget _build() {
    final data = widget.data;
    final barColor = widget.barColor;
    final secondary = widget.secondary;
    final context = this.context;
    final l10n = AppLocalizations.of(context);
    // The chart runs from "now"; the data covers [start, start+60 m) only.
    // Minutes outside that window have no forecast — [headEnd] bars before the
    // data begins (a fetch newer than its stamp) and everything from
    // [tailStart] on (the usual case: the hour ran out ahead of the clock).
    final elapsed = widget.elapsedMinutes;
    final headEnd = math.min(math.max(0, -elapsed), data.mm.length);
    final tailStart = math.min(
      math.max(data.mm.length - elapsed, 0),
      data.mm.length,
    );

    double valueAt(int i) {
      final source = i + elapsed;
      if (source < 0 || source >= data.mm.length) return 0;
      return math.min(data.mm[source], _Chart._maxMm);
    }

    // Minutes outside the forecast window carry no forecast — render their rods
    // invisible (toY 0) and paint one continuous grey band behind them via
    // fl_chart's own range annotation. The band's x1/x2 are fl_chart axis
    // values (a linear 0→1 map across the plot width), not bar indices — bar i
    // sits at `w/2 + i·eachSpace` px with `eachSpace = (width − 60w)/59` under
    // spaceBetween, so the width from LayoutBuilder converts index → axis value.
    bool hasDataAt(int i) => i >= headEnd && i < tailStart;

    final chart = LayoutBuilder(
      builder: (context, constraints) {
        const w = 2.5;
        final width = constraints.maxWidth;
        // Under spaceBetween every bar's centre sits `w/2 + k·(w + eachSpace)`
        // px — the bar's own width counts into the distribution, so adjacent
        // left edges are `(width − w)/(N−1)` apart. Left edge of bar [k] as a
        // 0→1 axis value:
        double barLeftEdge(int k) =>
            k * (width - w) / ((data.mm.length - 1) * width);
        final bar = BarChart(
          BarChartData(
            minY: 0,
            maxY: _Chart._maxMm,
            alignment: BarChartAlignment.spaceBetween,
            groupsSpace: 0,
            barGroups: [
              for (var i = 0; i < data.mm.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: hasDataAt(i) ? valueAt(i) : 0,
                      width: w,
                      color: hasDataAt(i) ? barColor : Colors.transparent,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(1),
                      ),
                    ),
                  ],
                ),
            ],
            // Minutes outside the forecast window are one continuous grey band
            // — drawn by fl_chart as a vertical range annotation, aligned to the
            // exact left/right edges of the missing bars. The hatch is painted
            // by a second, clipped overlay (below) that reuses the same edges.
            rangeAnnotations: RangeAnnotations(
              verticalRangeAnnotations: [
                if (headEnd > 0)
                  VerticalRangeAnnotation(
                    x1: 0,
                    x2: barLeftEdge(headEnd),
                    color: secondary.withValues(alpha: 0.12),
                  ),
                if (tailStart < data.mm.length)
                  VerticalRangeAnnotation(
                    x1: barLeftEdge(tailStart),
                    x2: 1,
                    color: secondary.withValues(alpha: 0.12),
                  ),
              ],
            ),
            // A solid X axis, plus 10 / 20 / 30 mm dashed guides — the fixed
            // Y ceiling makes them land on stable fractions of the chart
            // height. The 0 line is suppressed: it sits flush on the X axis,
            // where it would read as an axis rule rather than a guide.
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 10,
              getDrawingHorizontalLine: (value) => value == 0
                  ? FlLine(color: Colors.transparent, strokeWidth: 0)
                  : FlLine(
                      color: secondary.withValues(alpha: 0.35),
                      strokeWidth: 1,
                      dashArray: const [4, 4],
                    ),
            ),
            borderData: FlBorderData(
              show: true,
              border: Border(
                bottom: BorderSide(
                  color: secondary.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
            ),
            barTouchData: const BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              // No mm / numeric Y labels — height alone carries intensity.
              leftTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final minute = value.round();
                    if (!_Chart._ticks.contains(minute)) {
                      return const SizedBox.shrink();
                    }
                    final label = minute == 0
                        ? l10n.mapTimelineNow
                        : l10n.homeRainTrendMinute(minute);
                    final style = Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: secondary);
                    // fl_chart centres every title widget on its tick's axis
                    // position, so a bare [tick, label] row would push the tick
                    // left of the bar (X=0's lands off the chart). Mirroring the
                    // label width on the left re-centres the tick on the axis.
                    final labelWidth = _Chart._textWidth(label, style);
                    return Padding(
                      padding: EdgeInsets.only(
                        left: labelWidth + AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 1,
                            height: 6,
                            color: secondary.withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(label, style: style),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // Diagonal hatch + a centred "no data" label over the grey band. The
        // hatch is a plain overlay on top of the chart (the same x mapping the
        // annotation uses — no horizontal margin in fl_chart, so
        // `barLeftEdge × width` is the plot pixel), clipped to its own rect so
        // no line escapes into the data area, and limited to the plot band so
        // it never bleeds under the X-axis labels.
        final headX = barLeftEdge(headEnd) * width;
        final tailX = barLeftEdge(tailStart) * width;
        return Stack(
          children: [
            SizedBox.expand(child: bar),
            if (headEnd > 0)
              Positioned(
                left: 0,
                top: 0,
                width: headX,
                height: _Chart._plotBand,
                child: _NoDataLabel(
                  color: secondary,
                  text: l10n.homeRainTrendNoData,
                ),
              ),
            if (tailStart < data.mm.length)
              Positioned(
                left: tailX,
                top: 0,
                right: 0,
                height: _Chart._plotBand,
                child: _NoDataLabel(
                  color: secondary,
                  text: l10n.homeRainTrendNoData,
                ),
              ),
          ],
        );
      },
    );

    return SizedBox(height: _Chart._chartHeight, child: chart);
  }
}

/// "No data" label centred on the diagonal hatch. On bands too narrow for a
/// horizontal line (a tail only a few minutes wide) the text rotates to read
/// top-down instead.
class _NoDataLabel extends StatelessWidget {
  const _NoDataLabel({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: color.withValues(alpha: 0.6),
      fontWeight: FontWeight.w600,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final portrait = constraints.maxWidth < 44;
        final label = Text(text, style: style, softWrap: false);
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _HatchPainter(color)),
              Center(
                child: portrait
                    ? RotatedBox(quarterTurns: 1, child: label)
                    : label,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Diagonal-grey hatch for the no-forecast minutes, painted over the chart's
/// grey range annotation.
class _HatchPainter extends CustomPainter {
  const _HatchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final line = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..strokeWidth = 1.2;
    const step = 8.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
    }
  }

  @override
  bool shouldRepaint(covariant _HatchPainter oldDelegate) =>
      oldDelegate.color != color;
}
