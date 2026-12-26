/// The typhoon sheet's card for a tapped forecast point: its lead time and the
/// figures CWA predicts for it.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_bulletin_data.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The tapped forecast point; nothing while no point is selected.
class TyphoonWaypointCard extends StatelessWidget {
  const TyphoonWaypointCard({super.key, required this.layer});

  final TyphoonMapLayer layer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ValueListenableBuilder<String?>(
      valueListenable: layer.tapped,
      builder: (context, label, _) {
        if (label == null) return const SizedBox.shrink();
        final forecast = layer.forecastForLabel(label);
        final useZh = Localizations.localeOf(context).languageCode == 'zh';
        final dirLabel = typhoonDirectionLabel(
          forecast?.direction,
          useZh: useZh,
        );
        final state = forecast?.state;
        final stateNote = state == null || state.isEmpty
            ? null
            : (useZh
                      ? state.first
                      : (state.length > 1 ? state[1] : state.first))
                  .trim();
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.35),
              borderRadius: AppRadius.small,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _heading(
                  context,
                  label: label,
                  forecast: forecast,
                  theme: theme,
                  l10n: l10n,
                ),
                if (forecast != null) ...[
                  const _WaypointDivider(),
                  _metrics(
                    forecast,
                    dirLabel: dirLabel,
                    stateNote: stateNote,
                    l10n: l10n,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// The card's title row: which point is open, its lead time, and the close
  /// button.
  Widget _heading(
    BuildContext context, {
    required String label,
    required TrackForecast? forecast,
    required ThemeData theme,
    required AppLocalizations l10n,
  }) {
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.place, color: Colors.white, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  if (forecast != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.typhoonForecastLead(forecast.tau.toString()),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close, size: 18),
            onPressed: layer.clearForecastSelection,
          ),
        ],
      ),
    );
  }

  /// One row per figure the forecast carries, and CWA's note under them.
  Widget _metrics(
    TrackForecast forecast, {
    required String? dirLabel,
    required String? stateNote,
    required AppLocalizations l10n,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.md,
    ),
    child: Column(
      children: [
        if (forecast.pressure != null)
          _WaypointRow(
            icon: Icons.compress_outlined,
            label: l10n.typhoonLabelPressure,
            value: l10n.typhoonValueHpa(forecast.pressure!.toStringAsFixed(0)),
          ),
        if (forecast.wind != null)
          _WaypointRow(
            icon: Icons.air_outlined,
            label: l10n.typhoonLabelWind,
            value: l10n.typhoonValueMs(forecast.wind!.toStringAsFixed(0)),
          ),
        if (forecast.gust != null)
          _WaypointRow(
            icon: Icons.air,
            label: l10n.typhoonLabelGust,
            value: l10n.typhoonValueMs(forecast.gust!.toStringAsFixed(0)),
          ),
        if (forecast.speed != null)
          _WaypointRow(
            icon: Icons.navigation_outlined,
            label: l10n.typhoonLabelSpeed,
            value: l10n.typhoonValueKm(forecast.speed!.toStringAsFixed(0)),
          ),
        if (dirLabel != null && dirLabel.isNotEmpty)
          _WaypointRow(
            icon: Icons.explore_outlined,
            label: l10n.typhoonLabelDirection,
            value: dirLabel,
          ),
        if (forecast.r15 != null || forecast.r70 != null)
          const _WaypointDivider(indented: true),
        if (forecast.r15 != null)
          _WaypointRow(
            icon: Icons.radio_button_unchecked,
            label: l10n.typhoonLabelGaleAvg,
            value: l10n.typhoonValueKm(forecast.r15!.toStringAsFixed(0)),
          ),
        if (forecast.r70 != null)
          _WaypointRow(
            icon: Icons.radio_button_checked,
            label: l10n.typhoonLabelProbCircle,
            value: l10n.typhoonValueKm(forecast.r70!.toStringAsFixed(0)),
          ),
        if (stateNote != null && stateNote.isNotEmpty) ...[
          const _WaypointDivider(indented: true),
          _WaypointNote(text: stateNote),
        ],
      ],
    ),
  );
}

/// A thin rule grouping the waypoint rows; [indented] aligns it under the text
/// column (right of the leading icon), so the groups read as subdivisions.
class _WaypointDivider extends StatelessWidget {
  const _WaypointDivider({this.indented = false});

  final bool indented;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: indented ? AppSpacing.lg + AppSpacing.md : 0,
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
      ),
      child: Divider(
        height: 1,
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: 0.5),
      ),
    );
  }
}

/// Label | value row for a forecast metric — same icon hierarchy as the DPM
/// sheet: small grey caption over a weighted value, scanning by picture.
class _WaypointRow extends StatelessWidget {
  const _WaypointRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: colors.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Free-form note (the CWA forecast-state sentence) under the metric rows.
class _WaypointNote extends StatelessWidget {
  const _WaypointNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.info_outline,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
