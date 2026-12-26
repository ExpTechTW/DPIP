/// The one surface the astronomy pages are built from.
///
/// Every group on every astronomy page sits in the same inset rounded card, so
/// a table of planets reads as a peer of a list of twilight times rather than
/// as a different kind of thing. Shared rather than copied because the moon,
/// sun and planet pages are read one after another and any drift between them
/// shows immediately.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// One icon / label / value line.
typedef AstroReading = (IconData icon, String label, String value);

/// An inset rounded surface with a subtle hairline frame.
class AstroCard extends StatelessWidget {
  const AstroCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
          borderRadius: AppRadius.large,
          border: Border.all(
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.34 : 0.52,
            ),
            width: 0.8,
          ),
        ),
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}

/// A card of readings, divided.
class AstroReadings extends StatelessWidget {
  const AstroReadings({super.key, required this.rows});

  final List<AstroReading> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return AstroCard(
      child: Column(
        children: [
          for (final (index, (icon, label, value)) in rows.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: AppSpacing.lg + 32 + AppSpacing.md,
                endIndent: AppSpacing.lg,
                color: colors.outlineVariant.withValues(
                  alpha: isDark ? 0.32 : 0.45,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  _AstroIconChip(icon: icon),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(label, style: theme.textTheme.bodyMedium),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A pair of times that bracket an event — dawn either side of sunrise, dusk
/// either side of sunset. Rendered as one row so the pairing is visible.
class AstroSpan extends StatelessWidget {
  const AstroSpan({
    super.key,
    required this.icon,
    required this.label,
    required this.from,
    required this.to,
  });

  final IconData icon;
  final String label;
  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          _AstroIconChip(icon: icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: AppSpacing.sm),
          Text(
            // l10n-ignore: an en dash between two already-localised times
            '$from – $to',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// The hours under a curve that spans one Taipei day, midnight to midnight.
class AstroDayHours extends StatelessWidget {
  const AstroDayHours({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final tick in const ['00:00', '06:00', '12:00', '18:00', '24:00'])
          Text(tick, style: style),
      ],
    );
  }
}

/// A smooth curve through [pts] (Catmull–Rom, as cubic Béziers).
Path astroDayCurve(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final p0 = i == 0 ? pts[i] : pts[i - 1];
    final p1 = pts[i];
    final p2 = pts[i + 1];
    final p3 = i + 2 < pts.length ? pts[i + 2] : pts[i + 1];
    final cp1 = Offset(
      p1.dx + (p2.dx - p0.dx) / 6,
      p1.dy + (p2.dy - p0.dy) / 6,
    );
    final cp2 = Offset(
      p2.dx - (p3.dx - p1.dx) / 6,
      p2.dy - (p3.dy - p1.dy) / 6,
    );
    path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
  }
  return path;
}

class _AstroIconChip extends StatelessWidget {
  const _AstroIconChip({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return SizedBox.square(
      dimension: 32,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: isDark ? 0.14 : 0.09),
          borderRadius: AppRadius.small,
        ),
        child: Icon(icon, size: 17, color: colors.primary),
      ),
    );
  }
}
