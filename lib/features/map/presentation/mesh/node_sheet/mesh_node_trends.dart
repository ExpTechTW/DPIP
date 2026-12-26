/// The trends of one mesh node: its signal and battery over the last day, each
/// as a labelled sparkline.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/models/series_runs.dart';
import 'package:material_ui/material_ui.dart';

/// The trends of [node]; nothing while neither reading has two samples.
Widget meshNodeTrends({
  required MeshNode node,
  required MeshNodeStore store,
  required bool online,
}) {
  // A day of persisted samples with the live ring on top — the in-memory
  // ring alone covers minutes on a busy mesh. The ring renders immediately
  // while the day loads.
  return FutureBuilder<List<MeshNodeSample>>(
    future: store.dayHistoryOf(node.num),
    initialData: store.historyOf(node.num),
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _trendBlocks(
        context,
        snapshot.data ?? const [],
        online: online,
      ),
    ),
  );
}

List<Widget> _trendBlocks(
  BuildContext context,
  List<MeshNodeSample> samples, {
  required bool online,
}) {
  // Each entry carries **when** it was observed, not just what. The painter
  // needs both: a null splits the line, but so does a jump in time, and a
  // sample the node simply never produced leaves no null behind to find —
  // the recorder writes a row only when there is something to write, so an
  // hours-long silence is two adjacent entries, not a hole in the list.
  final snr = [
    for (final s in samples)
      (s.time, (s.snr == null || s.snr == 0) ? null : s.snr),
  ];
  final battery = [
    for (final s in samples)
      (
        s.time,
        (s.battery != null && s.battery! <= 100) ? s.battery!.toDouble() : null,
      ),
  ];
  var snrCount = 0, batteryCount = 0;
  for (final (_, v) in snr) {
    if (v != null) snrCount++;
  }
  for (final (_, v) in battery) {
    if (v != null) batteryCount++;
  }
  if (snrCount < 2 && batteryCount < 2) return const [];

  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  final showSnr = snrCount >= 2;
  final showBattery = batteryCount >= 2;

  return [
    const SizedBox(height: AppSpacing.lg),
    if (showSnr) ...[
      _TrendBlock(
        icon: Icons.network_check_outlined,
        label: l10n.meshtasticSnrTrend,
        // l10n-ignore: decibel unit
        unit: ' dB',
        values: snr,
        tone: online ? colors.primary : colors.outline,
      ),
      const SizedBox(height: AppSpacing.md),
    ],
    if (showBattery)
      _TrendBlock(
        icon: Icons.battery_std_outlined,
        label: l10n.meshtasticBatteryTrend,
        // l10n-ignore: percent unit
        unit: '%',
        values: battery,
        tone: colors.tertiary,
      ),
  ];
}

/// A labelled sparkline: the trend's name and current value on top, the line
/// itself below. Deliberately not a fl_chart — a 2-line plot needs no axes,
/// no tooltips, and no dependency draw, just a painter.
class _TrendBlock extends StatelessWidget {
  const _TrendBlock({
    required this.icon,
    required this.label,
    required this.unit,
    required this.values,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final String unit;

  /// When and what. A null value breaks the line; so does a gap in time.
  final List<SeriesPoint<double>> values;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    double? latest;
    for (final (_, v) in values.reversed) {
      if (v != null) {
        latest = v;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: colors.onSurfaceVariant),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: theme.textTheme.labelMedium),
            const Spacer(),
            Text(
              // l10n-ignore: current-value readout
              latest == null
                  ? '—'
                  : '${latest.toStringAsFixed(latest.abs() < 100 ? 1 : 0)}'
                        '$unit',
              style: theme.textTheme.labelMedium?.copyWith(
                color: tone,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 44,
          width: double.infinity,
          child: CustomPaint(
            painter: _SparklinePainter(values: values, tone: tone),
          ),
        ),
      ],
    );
  }
}

/// Draws a thin line through [values] with a soft fill beneath it, scaled so
/// the extremes sit on the block's top and bottom edges — a flat line should
/// still fill the block, or the eye reads it as "nothing happened".
///
/// The x axis is **time**, not position: samples are written on whatever
/// cadence the node was heard at, so plotting by index would compress a quiet
/// hour and stretch a busy one into the same width.
///
/// A break comes from a null value *or* a gap in time — see [splitSeriesRuns].
class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.values, required this.tone});

  final List<SeriesPoint<double>> values;
  final Color tone;

  @override
  void paint(Canvas canvas, Size size) {
    final present = [for (final (_, v) in values) ?v];
    if (present.isEmpty) return;
    var lo = present.first, hi = lo;
    for (final v in present) {
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    if (hi - lo < 1e-9) {
      // A perfectly flat series needs a band to breathe in, or the line is
      // invisible against the fill.
      lo -= 1;
      hi += 1;
    }
    final span = hi - lo;
    final t0 = values.first.$1.millisecondsSinceEpoch;
    final width = values.last.$1.millisecondsSinceEpoch - t0;
    final denom = width <= 0 ? 1 : width;

    Offset point(DateTime time, double value) => Offset(
      size.width * (time.millisecondsSinceEpoch - t0) / denom,
      size.height - size.height * (value - lo) / span,
    );

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = tone;
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tone.withValues(alpha: 0.22), tone.withValues(alpha: 0.02)],
      ).createShader(Offset.zero & size);

    // One run per stretch of genuinely continuous observation.
    Offset? last;
    for (final run in splitSeriesRuns(values)) {
      final points = [for (final (time, v) in run) point(time, v!)];
      last = points.last;
      if (points.length < 2) continue;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final fill = Path.from(path)
        ..lineTo(points.last.dx, size.height)
        ..lineTo(points.first.dx, size.height)
        ..close();
      canvas.drawPath(fill, fillPaint);
      canvas.drawPath(path, stroke);
    }

    // The latest reading still dots the line's end, wherever it sits.
    if (last != null) canvas.drawCircle(last, 3, Paint()..color = tone);
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.tone != tone;
}
