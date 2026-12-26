/// The typhoon sheet's fact table: position, motion, intensity and the storm
/// radii, in CWA's wording.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/format.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_bulletin_data.dart';
import 'package:dpip/features/typhoon/domain/storm_circle.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The table of [data]; a figure that is missing leaves its row out. [useZh]
/// picks the language of the heading.
Widget buildTyphoonFactTable({
  required TyphoonBulletinData data,
  required bool useZh,
  required ThemeData theme,
  required AppLocalizations l10n,
}) {
  final colors = theme.colorScheme;
  final TyphoonBulletinData(
    latitude: lat,
    longitude: lon,
    :speed,
    :pressure,
    :wind,
    :gust,
  ) = data;
  final dirLabel = typhoonDirectionLabel(data.direction, useZh: useZh);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: AppRadius.small,
      border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
    ),
    child: Column(
      children: [
        if (lat != null && lon != null)
          _TableRow(
            icon: Icons.place_outlined,
            label: l10n.typhoonLabelPosition,
            value: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  l10n.typhoonValueLat(trimTrailingZero(lat)),
                  style: _valueStyle(theme),
                ),
                Text(
                  l10n.typhoonValueLon(trimTrailingZero(lon)),
                  style: _valueStyle(theme),
                ),
              ],
            ),
          ),
        if (dirLabel != null && dirLabel.isNotEmpty)
          _TableRow(
            icon: Icons.explore_outlined,
            label: l10n.typhoonLabelDirection,
            value: Text(dirLabel, style: _valueStyle(theme)),
          ),
        if (speed != null)
          _TableRow(
            icon: Icons.navigation_outlined,
            label: l10n.typhoonLabelSpeed,
            value: Text(
              l10n.typhoonValueKm(speed.toStringAsFixed(0)),
              style: _valueStyle(theme),
            ),
          ),
        if (pressure != null)
          _TableRow(
            icon: Icons.compress_outlined,
            label: l10n.typhoonLabelPressure,
            value: Text(
              l10n.typhoonValueHpa(pressure.toStringAsFixed(0)),
              style: _valueStyle(theme),
            ),
          ),
        if (wind != null)
          _TableRow(
            icon: Icons.air_outlined,
            label: l10n.typhoonLabelWind,
            value: Text(
              l10n.typhoonValueMs(wind.toStringAsFixed(0)),
              style: _valueStyle(theme),
            ),
          ),
        if (gust != null)
          _TableRow(
            icon: Icons.air,
            label: l10n.typhoonLabelGust,
            value: Text(
              l10n.typhoonValueMs(gust.toStringAsFixed(0)),
              style: _valueStyle(theme),
            ),
            showDivider: data.c15 != null || data.c25 != null,
          ),
        if (data.c15 case final gale?)
          _StormRadiusBlock(
            title: l10n.typhoonLabelGaleAvg,
            circle: gale,
            accent: const Color(0xFF9C27B0),
          ),
        if (data.c25 case final storm?)
          _StormRadiusBlock(
            title: l10n.typhoonLabelStormAvg,
            circle: storm,
            accent: const Color(0xFFFFA000),
            showDivider: false,
          ),
      ],
    ),
  );
}

TextStyle? _valueStyle(ThemeData theme) => theme.textTheme.bodyMedium?.copyWith(
  fontWeight: FontWeight.w600,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// Label | value row with a hairline divider — table-like bulletin layout.
class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.label,
    required this.value,
    this.icon,
    this.showDivider = true,
  });

  final String label;
  final Widget value;

  /// Leading glyph, so the fact sheet scans by picture (position → place pin,
  /// motion → heading, pressure → gauge) instead of by caption.
  final IconData? icon;

  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final icon = this.icon;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              )
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              flex: 5,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 4,
              child: Align(alignment: Alignment.centerRight, child: value),
            ),
          ],
        ),
      ),
    );
  }
}

/// Average radius row + 2×2 quadrant cells.
class _StormRadiusBlock extends StatelessWidget {
  const _StormRadiusBlock({
    required this.title,
    required this.circle,
    required this.accent,
    this.showDivider = true,
  });

  final String title;
  final StormCircle circle;
  final Color accent;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              )
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm + 2,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  l10n.typhoonValueKm(circle.avg.toStringAsFixed(0)),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _QuadCell(
                    label: l10n.typhoonLabelNw,
                    value: l10n.typhoonValueKm(circle.nw.toStringAsFixed(0)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _QuadCell(
                    label: l10n.typhoonLabelNe,
                    value: l10n.typhoonValueKm(circle.ne.toStringAsFixed(0)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _QuadCell(
                    label: l10n.typhoonLabelSw,
                    value: l10n.typhoonValueKm(circle.sw.toStringAsFixed(0)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _QuadCell(
                    label: l10n.typhoonLabelSe,
                    value: l10n.typhoonValueKm(circle.se.toStringAsFixed(0)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One quadrant's radius inside a [_StormRadiusBlock].
class _QuadCell extends StatelessWidget {
  const _QuadCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.7),
        borderRadius: AppRadius.small,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
