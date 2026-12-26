/// Compact active-events list for the collapsed home sheet.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_weather_palette.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Builds the row of one active [card]: how an event card is drawn belongs to
/// the events feature, which this feature may not import, so the app layer
/// provides this (`app_router.dart` hands it the events list's own row, which
/// opens the card's detail with [regionCode]'s text).
///
/// [foreground] and [secondary] are the inks of the sky the row is drawn over.
typedef HomeEventRowBuilder = Widget Function(
  BuildContext context,
  EventCard card, {
  required String? regionCode,
  required Color foreground,
  required Color secondary,
});

/// Active (realtime) disaster notices under the home header. While the sheet is
/// at rest the list sits flush on the sheet (no card fill); once flush
/// full-screen it picks up the same glass card as the weather blocks above.
///
/// Always shows *some* area's notices, so it is only mounted for an area we can
/// name — `HomeContent` drops it entirely for 所在地 with no GPS fix rather than
/// having this widget carry a "nowhere" state.
class HomeActiveEventsSection extends StatelessWidget {
  const HomeActiveEventsSection({
    super.key,
    this.areaIndex,
    this.reveal = 0,
    this.expanded = false,
    this.sky,
    this.weatherMode = WeatherMode.auto,
  });

  /// During a slide the outgoing panel is still mounted. Never put the
  /// incoming township's events under that other panel's header.
  final int? areaIndex;

  /// Weather-backdrop reveal (0→1) — glass + lightened foregrounds.
  final double reveal;

  /// Sheet is flush full-screen — apply the glass card surface.
  final bool expanded;

  /// The sky colour the card tints itself from — `SkyLutCache.cardAmbient`, or
  /// null when no backdrop is running. The card is a film of the sky, so
  /// without one there is nothing for it to be a film *of* and it falls back
  /// to an opaque plate.
  final Color? sky;

  /// Backdrop sky mode — decides whether card ink goes dark or white as the
  /// card dissolves into the sky.
  final WeatherMode weatherMode;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeActiveEventsController>();
    if (!controller.hasArea) return const SizedBox.shrink();
    if (areaIndex != null) {
      final selected = context.select<RegionStore, int>((s) => s.selectedIndex);
      if (areaIndex != selected) return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = HomeWeatherPalette.resolve(
      colors,
      reveal: reveal,
      sky: sky,
      weatherMode: weatherMode,
    );
    final foreground = palette.foreground;
    final secondary = palette.secondary;
    final accent = palette.accent;
    final events = controller.events;
    final rowBuilder = events.isEmpty
        ? null
        : context.watch<HomeEventRowBuilder>();

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.notifications_active_outlined,
              size: expanded ? 16 : 18,
              color: expanded
                  ? Color.lerp(secondary, accent, reveal)
                  : secondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                l10n.homeActiveEventsTitle,
                style:
                    (expanded
                            ? theme.textTheme.labelLarge
                            : theme.textTheme.titleSmall)
                        ?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                          letterSpacing: expanded ? 0.3 : null,
                        ),
              ),
            ),
            if (controller.loading)
              Semantics(
                label: events.isEmpty ? null : l10n.commonLoading,
                excludeSemantics: true,
                child: InlineLoading(size: 14, color: secondary),
              ),
          ],
        ),
        // Each row pads itself by AppSpacing.xs above and below (see
        // `_homeEventRow` in app_router.dart), which makes up the rest.
        SizedBox(height: events.isEmpty ? AppSpacing.md : AppSpacing.sm),
        if (controller.loading && events.isEmpty)
          Text(
            l10n.commonLoading,
            style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
          )
        else if (controller.failure != null)
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: AppSpacing.sm,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.commonFetchFailed,
                  style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
                ),
              ),
              TextButton(
                onPressed: controller.refresh,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: Text(l10n.commonRetry),
              ),
            ],
          )
        else if (events.isEmpty)
          expanded
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.cardInnerFill,
                    borderRadius: AppRadius.medium,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: accent,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.homeActiveEventsEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Text(
                  l10n.homeActiveEventsEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
                ),
        for (var i = 0; i < events.length; i++) ...[
          if (expanded && i > 0)
            Divider(height: 1, thickness: 0.7, color: palette.divider),
          KeyedSubtree(
            key: ValueKey((controller.regionCode, events[i].id)),
            child: rowBuilder!(
              context,
              events[i],
              regionCode: controller.regionCode,
              foreground: foreground,
              secondary: secondary,
            ),
          ),
        ],
      ],
    );

    if (!expanded) return body;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: AppRadius.large,
        border: Border.all(color: palette.cardBorder, width: 0.8),
      ),
      child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: body),
    );
  }
}
