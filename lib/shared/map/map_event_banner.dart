/// The heading of the event map's sheet.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:material_ui/material_ui.dart';

/// Which event the purple area on the map is: its icon, title and subtitle.
///
/// The line under the title says why there is no area when there is none — still
/// loading, failed, or a card that covers no place — so an empty map never
/// reads as "nowhere is affected" without saying so.
class MapEventBanner extends StatelessWidget {
  const MapEventBanner({super.key, required this.focus});

  final MapEventFocus focus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final note = focus.loading
        ? l10n.commonLoading
        : focus.failed
        ? l10n.mapEventAreaFailed
        : focus.hasArea
        ? null
        : l10n.mapEventNoArea;
    final subtitle = note ?? focus.subtitle;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.primaryContainer,
          ),
          child: focus.loading
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onPrimaryContainer,
                  ),
                )
              : Icon(focus.icon, size: 22, color: colors.onPrimaryContainer),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                focus.title.isEmpty ? '—' : focus.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
