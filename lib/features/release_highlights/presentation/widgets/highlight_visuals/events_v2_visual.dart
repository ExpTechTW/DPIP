/// The `events_v2` highlight: the events list and its status grammar.
library;

import 'package:dpip/app/theme/app_caution.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/weather/weather_icons.dart' as weather;
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Renders DPIP's real hazard glyphs (`weather_icons.dart`), `ColorScheme`
/// tones, `EventStatusChip` / `AppCaution` rules, and the live CWA 0–7
/// `IntensityColors.discrete` scale.
class EventsV2Visual extends StatelessWidget {
  const EventsV2Visual({super.key, required this.card, required this.tag});

  final ReleaseHighlightCard card;
  final String tag;

  static const _intensityLabels = [
    '0',
    '1',
    '2',
    '3',
    '4',
    '5\u207B',
    '5\u207A',
    '6\u207B',
    '6\u207A',
    '7',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final oldLabel = card.stats.isNotEmpty
        ? localized(card.stats[0].label, tag)
        : 'v1';
    final newLabel = card.stats.length > 1
        ? localized(card.stats[1].label, tag)
        : 'v2';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 26.4 -> 27.1 transition header.
        Row(
          children: [
            const _VersionPill(label: '26.4', active: false),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                oldLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const _VersionPill(label: '27.1', active: true),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                newLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _hazardBadges(theme, l10n),
        const SizedBox(height: AppSpacing.md),
        _statusChips(context, theme, l10n),
        const SizedBox(height: AppSpacing.md),
        _intensityScale(),
      ],
    );
  }

  /// Real Material Symbols hazard badges.
  Widget _hazardBadges(ThemeData theme, AppLocalizations l10n) {
    final colors = theme.colorScheme;
    // Exact hazard icon + ColorScheme tone mapping from event_hazard_style.dart.
    final hazards = [
      (
        weather.earthquake,
        l10n.eventHazardEarthquake,
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      (
        weather.rainy,
        l10n.eventHazardHeavyRain,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      (
        weather.valve,
        l10n.eventHazardDamRelease,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      (
        weather.thunderstorm,
        l10n.eventHazardThunderstorm,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      (
        Icons.landslide_outlined,
        l10n.eventHazardDebrisFlow,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    ];

    return Row(
      children: [
        for (final (icon, label, fill, ink) in hazards)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: fill,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: ink),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Real EventStatusChip + EventUntranslatedTag grammar.
  Widget _statusChips(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final colors = theme.colorScheme;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _StatusSpecimenChip(
          label: l10n.eventStatusActive,
          fill: colors.primary,
          ink: colors.onPrimary,
        ),
        _StatusSpecimenChip(
          label: l10n.eventStatusEnded,
          fill: colors.surfaceContainerHighest,
          ink: colors.onSurfaceVariant,
        ),
        _StatusSpecimenChip(
          label: l10n.eventStatusCancelled,
          fill: Colors.transparent,
          ink: colors.onSurfaceVariant,
          border: colors.outline,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppCaution.container(context),
            borderRadius: AppRadius.small,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.translate,
                size: 11,
                color: AppCaution.onContainer(context),
              ),
              const SizedBox(width: 4),
              Text(
                l10n.eventUntranslatedTag,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppCaution.onContainer(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Real CWA 0–7 discrete palette (live colour-vision corrected).
  Widget _intensityScale() {
    return Row(
      children: [
        for (var level = 0; level < _intensityLabels.length; level++) ...[
          Expanded(
            child: Container(
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: IntensityColors.discrete(level),
                borderRadius: BorderRadius.circular(5),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    _intensityLabels[level],
                    style: TextStyle(
                      color: IntensityColors.onDiscrete(level),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (level < _intensityLabels.length - 1) const SizedBox(width: 3),
        ],
      ],
    );
  }
}

class _StatusSpecimenChip extends StatelessWidget {
  const _StatusSpecimenChip({
    required this.label,
    required this.fill,
    required this.ink,
    this.border,
  });

  final String label;
  final Color fill;
  final Color ink;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadius.small,
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: ink, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _VersionPill extends StatelessWidget {
  const _VersionPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: active
            ? colors.primary.withValues(alpha: 0.16)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: active ? colors.primary : colors.onSurfaceVariant,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
