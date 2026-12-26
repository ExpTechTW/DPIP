import 'package:dpip/app/theme/app_radius.dart';
import 'package:material_ui/material_ui.dart';

/// Calm single-accent squircle backing for settings and link row icons.
///
/// In-app destinations use a subtle primary wash (matching the Data hub and
/// astronomy readings); external links pass `accent: false` for a quieter
/// neutral surface so the two tiers separate without introducing extra hues.
class MoreIconChip extends StatelessWidget {
  const MoreIconChip({
    super.key,
    required this.icon,
    this.accent = true,
    this.size = 34,
    this.iconSize = 18,
  });

  final IconData icon;
  final bool accent;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final fill = accent
        ? colors.primary.withValues(alpha: isDark ? 0.14 : 0.09)
        : colors.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.62 : 0.72,
          );
    final fg = accent ? colors.primary : colors.onSurfaceVariant;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: AppRadius.small),
        child: Icon(icon, size: iconSize, color: fg),
      ),
    );
  }
}
