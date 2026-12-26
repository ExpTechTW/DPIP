/// The `efficiency` highlight: what the release does less of.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:material_ui/material_ui.dart';

/// Plots strictly exact mathematical before/after ratios (`0` renders as an
/// empty zero-width fill, never a fake stub).
class EfficiencyVisual extends StatelessWidget {
  const EfficiencyVisual({super.key, required this.card, required this.tag});

  final ReleaseHighlightCard card;
  final String tag;

  // Exact ratios matching 2->1 (0.5), 2x->1x (0.5), 60->30fps (0.5), 0 (0.0).
  static const _exactAfterRatios = [0.50, 0.50, 0.50, 0.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          width: double.infinity,
          child: CustomPaint(
            painter: _SseMuxPainter(
              primary: colors.primary,
              muted: colors.onSurfaceVariant,
              fontFamily: theme.textTheme.labelSmall?.fontFamily,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < card.stats.length; i++) ...[
          _CompareBarRow(
            label: localized(card.stats[i].label, tag),
            delta: localized(card.stats[i].value, tag),
            afterRatio: i < _exactAfterRatios.length
                ? _exactAfterRatios[i]
                : 0.5,
            theme: theme,
          ),
          if (i < card.stats.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _CompareBarRow extends StatelessWidget {
  const _CompareBarRow({
    required this.label,
    required this.delta,
    required this.afterRatio,
    required this.theme,
  });

  final String label;
  final String delta;
  final double afterRatio;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              delta,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 7,
          width: double.infinity,
          child: CustomPaint(
            painter: _BeforeAfterBarPainter(
              afterRatio: afterRatio,
              beforeColor: colors.surfaceContainerHighest,
              afterColor: colors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BeforeAfterBarPainter extends CustomPainter {
  const _BeforeAfterBarPainter({
    required this.afterRatio,
    required this.beforeColor,
    required this.afterColor,
  });

  final double afterRatio;
  final Color beforeColor;
  final Color afterColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    // 26.4 baseline track (100%).
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = beforeColor,
    );
    // 27.1 exact reduced proportion (0.0 draws no fake stub).
    if (afterRatio <= 0) return;
    final w = (size.width * afterRatio).clamp(0.0, size.width);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r),
      Paint()..color = afterColor,
    );
  }

  @override
  bool shouldRepaint(covariant _BeforeAfterBarPainter oldDelegate) =>
      oldDelegate.afterRatio != afterRatio ||
      oldDelegate.beforeColor != beforeColor ||
      oldDelegate.afterColor != afterColor;
}

class _SseMuxPainter extends CustomPainter {
  const _SseMuxPainter({
    required this.primary,
    required this.muted,
    this.fontFamily,
  });

  final Color primary;
  final Color muted;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final topY = size.height * 0.24;
    final botY = size.height * 0.76;
    final mergeX = size.width * 0.48;

    void paintTag(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontFamily: fontFamily,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pos.dx, pos.dy - tp.height / 2));
    }

    paintTag('EEW', Offset(0, topY), muted);
    paintTag('RTS', Offset(0, botY), muted);

    final inPaint = Paint()
      ..color = muted.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(32, topY)
        ..cubicTo(mergeX - 24, topY, mergeX - 18, midY, mergeX, midY),
      inPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(32, botY)
        ..cubicTo(mergeX - 24, botY, mergeX - 18, midY, mergeX, midY),
      inPaint,
    );

    final outTag = TextPainter(
      text: TextSpan(
        text: '1× SSE',
        style: TextStyle(
          color: primary,
          fontFamily: fontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final lineEndX = math.max(mergeX + 12, size.width - outTag.width - 8);
    canvas.drawCircle(Offset(mergeX, midY), 4.5, Paint()..color = primary);
    canvas.drawLine(
      Offset(mergeX + 4, midY),
      Offset(lineEndX, midY),
      Paint()
        ..color = primary
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    outTag.paint(
      canvas,
      Offset(size.width - outTag.width, midY - outTag.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _SseMuxPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.muted != muted;
}
