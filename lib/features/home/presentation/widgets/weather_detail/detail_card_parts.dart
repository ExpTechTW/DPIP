import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Two tiles side by side at equal height, or stacked when [singleColumn].
class HomeBentoRow extends StatelessWidget {
  const HomeBentoRow({
    super.key,
    required this.singleColumn,
    required this.gutter,
    required this.left,
    required this.right,
  });

  final bool singleColumn;
  final double gutter;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    if (singleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          left,
          SizedBox(height: gutter),
          right,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          SizedBox(width: gutter),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// The frame every detail tile shares: fill, hairline border and padding.
class HomeBentoCard extends StatelessWidget {
  const HomeBentoCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md + 2),
  });

  final HomeWeatherPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: AppRadius.large,
        border: Border.all(color: palette.cardBorder, width: 0.8),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A tile's first line: icon, title and an optional widget at the end.
class HomeCardTitleRow extends StatelessWidget {
  const HomeCardTitleRow({
    super.key,
    required this.icon,
    required this.title,
    required this.palette,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final HomeWeatherPalette palette;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: palette.accent),
        const SizedBox(width: AppSpacing.xs + 2),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              color: palette.secondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing case final widget?) ...[
          const SizedBox(width: AppSpacing.xs),
          // Aligned within its slot, not just text-aligned: the Flexible's
          // slot is half the row, and a widget left at its start sat mid-card
          // instead of against the edge.
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: widget,
            ),
          ),
        ],
      ],
    );
  }
}

/// A label at the start and its value at the end of one line.
class HomeMetricLine extends StatelessWidget {
  const HomeMetricLine({
    super.key,
    required this.label,
    required this.value,
    required this.palette,
    this.highlight = false,
  });

  final String label;
  final String value;
  final HomeWeatherPalette palette;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.secondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          flex: 3,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: highlight ? palette.accent : palette.foreground,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The thin rule between two groups of lines in a tile.
class HomeHairline extends StatelessWidget {
  const HomeHairline({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 0.8,
    margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
    color: color,
  );
}

/// A small label above its value, centred, for a row of equal columns.
class HomeMiniColumnStat extends StatelessWidget {
  const HomeMiniColumnStat({
    super.key,
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: palette.secondary,
            fontSize: 10.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// An icon and a short text on a rounded inner fill.
class HomeCompactStatChip extends StatelessWidget {
  const HomeCompactStatChip({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final HomeWeatherPalette palette;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.cardInnerFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs + 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: palette.accent),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: palette.foreground,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
