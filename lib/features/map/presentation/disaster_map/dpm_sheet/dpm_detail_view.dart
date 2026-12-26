/// The parts every disaster-prevention point is shown with: the title row, the
/// labelled rows, the rule between groups of them, and the loading state.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/maps_launcher.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';

/// Title row + optional subtitle + detail rows for a DPM point.
///
/// The badge echoes the sub-layer's marker colour, so a sheet about an AED
/// reads as red, a restroom blue, a shelter orange — the header is the one
/// place on the sheet that names which of the three the point is.
class DpmDetailView extends StatelessWidget {
  const DpmDetailView({
    super.key,
    required this.accent,
    required this.icon,
    required this.name,
    required this.place,
    required this.onClose,
    this.mapsTarget,
    required this.body,
  });

  final Color accent;
  final IconData icon;
  final String name;
  final String place;
  final VoidCallback onClose;
  final MapLaunchTarget? mapsTarget;
  final List<Widget> body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      if (place.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          place,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (mapsTarget != null)
                IconButton.filledTonal(
                  tooltip: l10n.dpmOpenInMaps,
                  onPressed: () => pickAndOpenMapApp(context, mapsTarget!),
                  icon: const Icon(Icons.directions_outlined),
                ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...body,
        ],
      ),
    );
  }
}

/// A thin rule grouping related detail rows — the only structure the sheets
/// body gets, so a long AED list reads as address / category / hours / contact
/// instead of one undifferentiated wall.
class DpmDetailDivider extends StatelessWidget {
  const DpmDetailDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Divider(
        height: 1,
        color: Theme.of(context).colorScheme.outlineVariant
            .withValues(alpha: 0.5),
      ),
    );
  }
}

/// Holds the place of the rows while the detail is fetched.
class DpmDetailLoading extends StatelessWidget {
  const DpmDetailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Center(child: InlineLoading()),
    );
  }
}

/// One labelled value; draws nothing when the value is empty.
class DpmDetailRow extends StatelessWidget {
  const DpmDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.emphasized = false,
    this.onTap,
  });

  final String label;
  final String value;

  /// Leading glyph for the row, so a long list scans by picture before text.
  final IconData? icon;

  /// Draws the value in the theme's primary colour — for the one number a
  /// reader is actually here for (capacity, grade, emergency phone).
  final bool emphasized;

  /// Makes the whole row tappable (e.g. dialling the emergency phone) and
  /// hints at it with a trailing chevron.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final icon = this.icon;
    final onTap = this.onTap;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: colors.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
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
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
                  color: emphasized ? colors.primary : null,
                ),
              ),
            ],
          ),
        ),
        if (onTap != null)
          Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: onTap == null
          ? row
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppSpacing.xs),
              child: row,
            ),
    );
  }
}
