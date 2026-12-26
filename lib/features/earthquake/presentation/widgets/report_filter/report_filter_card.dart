import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// One filter: an icon, a title, its current value and the control.
class ReportFilterCard extends StatelessWidget {
  const ReportFilterCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.medium,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: colors.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
  }
}

/// The current value of a filter, at the end of its card title.
class ReportFilterValuePill extends StatelessWidget {
  const ReportFilterValuePill({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: AppMotion.fast,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: AppRadius.small,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colors.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// A card with one range slider. [context] is the one the slider theme is
/// read from; [value] is the text in the pill.
Widget reportFilterRangeCard(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String value,
  required RangeValues values,
  required double min,
  required double max,
  required int divisions,
  required RangeLabels labels,
  required ValueChanged<RangeValues> onChanged,
}) {
  return ReportFilterCard(
    icon: icon,
    title: title,
    trailing: ReportFilterValuePill(label: value),
    child: SliderTheme(
      data: _sliderTheme(context),
      child: RangeSlider(
        values: values,
        min: min,
        max: max,
        divisions: divisions,
        labels: labels,
        onChanged: onChanged,
      ),
    ),
  );
}

SliderThemeData _sliderTheme(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return SliderTheme.of(context).copyWith(
    trackHeight: 4,
    activeTrackColor: colors.primary,
    inactiveTrackColor: colors.surfaceContainerHighest,
    thumbColor: colors.primary,
    overlayColor: colors.primary.withValues(alpha: 0.12),
    valueIndicatorColor: colors.primary,
    rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 10),
    showValueIndicator: ShowValueIndicator.onlyForContinuous,
  );
}
