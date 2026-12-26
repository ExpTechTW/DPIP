/// The alert card at the foot of the report replay.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/presentation/widgets/eew_card.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/eew/alert_cycle_chip.dart';
import 'package:material_ui/material_ui.dart';

/// The replay's EEW alert card — one alert at a time, tapping cycles through
/// the active set (see the count chip). Wraps the same [EewCardContent] the
/// earthquake monitor's [EewCard] uses (same feature, so no layering issue)
/// in its own bordered, tappable frame, so the header/tiles can't drift
/// between the two; the countdown ticks against the replay's own clock so a
/// historical alert counts down from its timeline, not real now.
class ReplayEewAlertCard extends StatelessWidget {
  const ReplayEewAlertCard({
    super.key,
    required this.eew,
    required this.clock,
    required this.position,
    required this.count,
    this.onTap,
  });

  final Eew eew;

  /// The instant the S-wave countdown is measured against — the replay clock.
  final DateTime Function() clock;

  /// This alert's 1-based position within [count]; the chip only shows when
  /// there is more than one alert to cycle through.
  final int position;

  /// The number of currently-active alerts.
  final int count;

  /// Advances to the next alert; null when it is the only one.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final originUtc = DateTime.fromMillisecondsSinceEpoch(eew.info.time);
    final maxIntensity = Intensity.displayForReport(eew.info.max, originUtc);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      color: colors.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        // The border reads off the same discrete scale as the badge — a
        // calm/low reading stays close to the neutral outline it replaces,
        // a severe one is unmistakable before you even read the number.
        side: BorderSide(
          color: IntensityColors.discrete(maxIntensity.colorLevel),
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: EewCardContent(
            eew: eew,
            clock: clock,
            trailing: count > 1
                ? AlertCycleChip(position: position, count: count)
                : null,
          ),
        ),
      ),
    );
  }
}
