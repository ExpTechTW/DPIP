/// The bar chart of the home sheet's rain-trend card.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/weather/domain/rain/rain_hour_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// The trend's bar chart: one rod per minute, no mm / numeric Y labels — height
/// alone carries intensity; the bottom axis labels minutes from now.
///
/// Stateful so the chart object is only rebuilt when an input actually
/// changes: the sheet's scroll tick rebuilds this subtree every frame, and
/// fl_chart re-lays-out the whole 60-rod set on every build even when the data
/// is identical.
class RainTrendChart extends StatefulWidget {
  const RainTrendChart({
    super.key,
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
  State<RainTrendChart> createState() => _RainTrendChartState();
}

class _RainTrendChartState extends State<RainTrendChart> {
  late Widget _chart = _build();

  @override
  void didUpdateWidget(covariant RainTrendChart oldWidget) {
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
    final secondary = widget.secondary;
    final context = this.context;
    final l10n = AppLocalizations.of(context);
    final window = _ForecastWindow(data.mm, widget.elapsedMinutes);
    final chart = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bar = _barChart(context, l10n, window, width);

        // Diagonal hatch + a centred "no data" label over the grey band. The
        // hatch is a plain overlay on top of the chart (the same x mapping the
        // annotation uses — no horizontal margin in fl_chart, so
        // `barLeftEdge × width` is the plot pixel), clipped to its own rect so
        // no line escapes into the data area, and limited to the plot band so
        // it never bleeds under the X-axis labels.
        final headX = window.barLeftEdge(window.headEnd, width) * width;
        final tailX = window.barLeftEdge(window.tailStart, width) * width;
        return Stack(
          children: [
            SizedBox.expand(child: bar),
            if (window.headEnd > 0)
              Positioned(
                left: 0,
                top: 0,
                width: headX,
                height: RainTrendChart._plotBand,
                child: _NoDataLabel(
                  color: secondary,
                  text: l10n.homeRainTrendNoData,
                ),
              ),
            if (window.tailStart < data.mm.length)
              Positioned(
                left: tailX,
                top: 0,
                right: 0,
                height: RainTrendChart._plotBand,
                child: _NoDataLabel(
                  color: secondary,
                  text: l10n.homeRainTrendNoData,
                ),
              ),
          ],
        );
      },
    );

    return SizedBox(height: RainTrendChart._chartHeight, child: chart);
  }

  /// The bars, the guides and the axis, [width] px wide.
  Widget _barChart(
    BuildContext context,
    AppLocalizations l10n,
    _ForecastWindow window,
    double width,
  ) {
    final data = widget.data;
    final secondary = widget.secondary;
    // Minutes outside the forecast window carry no forecast — render their rods
    // invisible (toY 0) and paint one continuous grey band behind them via
    // fl_chart's own range annotation. The band's x1/x2 are fl_chart axis
    // values (a linear 0→1 map across the plot width), not bar indices — bar i
    // sits at `w/2 + i·eachSpace` px with `eachSpace = (width − 60w)/59` under
    // spaceBetween, so the width from LayoutBuilder converts index → axis value.
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: RainTrendChart._maxMm,
        alignment: BarChartAlignment.spaceBetween,
        groupsSpace: 0,
        barGroups: [
          for (var i = 0; i < data.mm.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: window.hasDataAt(i) ? window.valueAt(i) : 0,
                  width: _ForecastWindow.barWidth,
                  color: window.hasDataAt(i)
                      ? widget.barColor
                      : Colors.transparent,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(1),
                  ),
                ),
              ],
            ),
        ],
        // Minutes outside the forecast window are one continuous grey band
        // — drawn by fl_chart as a vertical range annotation, aligned to the
        // exact left/right edges of the missing bars. The hatch is painted by a
        // second, clipped overlay (in [_build]) that reuses the same edges.
        rangeAnnotations: RangeAnnotations(
          verticalRangeAnnotations: [
            if (window.headEnd > 0)
              VerticalRangeAnnotation(
                x1: 0,
                x2: window.barLeftEdge(window.headEnd, width),
                color: secondary.withValues(alpha: 0.12),
              ),
            if (window.tailStart < data.mm.length)
              VerticalRangeAnnotation(
                x1: window.barLeftEdge(window.tailStart, width),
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
              getTitlesWidget: (value, _) =>
                  _minuteTitle(context, l10n, value.round()),
            ),
          ),
        ),
      ),
    );
  }

  /// The tick and label under [minute]'s bar — nothing under a minute that is
  /// not one of [RainTrendChart._ticks].
  Widget _minuteTitle(BuildContext context, AppLocalizations l10n, int minute) {
    if (!RainTrendChart._ticks.contains(minute)) {
      return const SizedBox.shrink();
    }
    final label = minute == 0
        ? l10n.mapTimelineNow
        : l10n.homeRainTrendMinute(minute);
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: widget.secondary);
    // fl_chart centres every title widget on its tick's axis position, so a
    // bare [tick, label] row would push the tick left of the bar (X=0's lands
    // off the chart). Mirroring the label width on the left re-centres the tick
    // on the axis.
    final labelWidth = RainTrendChart._textWidth(label, style);
    return Padding(
      padding: EdgeInsets.only(left: labelWidth + AppSpacing.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 1,
            height: 6,
            color: widget.secondary.withValues(alpha: 0.5),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(label, style: style),
        ],
      ),
    );
  }
}

/// Which minutes of the chart have a forecast, and where their bars stand.
///
/// The chart runs from "now"; the data covers [start, start+60 m) only. Minutes
/// outside that window have no forecast — [headEnd] bars before the data begins
/// (a fetch newer than its stamp) and everything from [tailStart] on (the usual
/// case: the hour ran out ahead of the clock).
class _ForecastWindow {
  _ForecastWindow(this._mm, this._elapsed)
    : headEnd = math.min(math.max(0, -_elapsed), _mm.length),
      tailStart = math.min(math.max(_mm.length - _elapsed, 0), _mm.length);

  final List<double> _mm;
  final int _elapsed;
  final int headEnd;
  final int tailStart;

  /// How wide one bar is drawn, in px — `w` in [barLeftEdge].
  static const double barWidth = 2.5;

  bool hasDataAt(int i) => i >= headEnd && i < tailStart;

  double valueAt(int i) {
    final source = i + _elapsed;
    if (source < 0 || source >= _mm.length) return 0;
    return math.min(_mm[source], RainTrendChart._maxMm);
  }

  /// The left edge of bar [k] as a 0→1 axis value.
  ///
  /// Under spaceBetween every bar's centre sits `w/2 + k·(w + eachSpace)` px —
  /// the bar's own width counts into the distribution, so adjacent left edges
  /// are `(width − w)/(N−1)` apart.
  double barLeftEdge(int k, double width) =>
      k * (width - barWidth) / ((_mm.length - 1) * width);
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
