/// Authentic, production-faithful visual specimens for release-highlight
/// overview pages.
///
/// Every visual avoids fabricated readings or decorative fake charts. Each one
/// is a file of its own under `highlight_visuals/`, which says what its card
/// is drawn from; this file only chooses the one for a card and frames it.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/ai_seismometer_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/efficiency_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/events_v2_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/home_weather_ui_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/live_eew_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/location_resilience_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/map_timeline_visual.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/report_share_visual.dart';
import 'package:material_ui/material_ui.dart';

/// Builds the authentic full-width visual showcase for an overview [card], or
/// `null` when the card ID has no dedicated specimen.
Widget? buildHighlightVisual({
  required ReleaseHighlightCard card,
  required String localeTag,
}) => switch (card.id) {
  'live_eew' => const _SpecimenStage(child: LiveEewVisual()),
  'home_weather_ui' => const _SpecimenStage(
    padded: false,
    child: HomeWeatherUiVisual(),
  ),
  'events_v2' => _SpecimenStage(
    child: EventsV2Visual(card: card, tag: localeTag),
  ),
  'report_share' => const _SpecimenStage(child: ReportShareVisual()),
  'map_timeline' => const _SpecimenStage(child: MapTimelineVisual()),
  'ai_seismometer' => const _SpecimenStage(child: AiSeismometerVisual()),
  'location_resilience' => const _SpecimenStage(
    child: LocationResilienceVisual(),
  ),
  'efficiency' => _SpecimenStage(
    child: EfficiencyVisual(card: card, tag: localeTag),
  ),
  _ => null,
};

/// Clean edge-to-edge specimen container with restrained hairline framing and
/// clamped text scale so authentic UI replicas never overflow at 1.4× text.
class _SpecimenStage extends StatelessWidget {
  const _SpecimenStage({required this.child, this.padded = true});

  final Widget child;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainer : colors.surfaceContainerLow,
        borderRadius: AppRadius.large,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.48),
          width: 0.8,
        ),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.05,
        child: padded
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.md + 2),
                child: child,
              )
            : child,
      ),
    );
  }
}
