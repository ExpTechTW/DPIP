import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_label_width.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:material_ui/material_ui.dart';

/// Single selection above the preview. Use full rows when the names no
/// longer fit side by side at the user's text size.
class EarthquakeShareFormatBar extends StatelessWidget {
  const EarthquakeShareFormatBar({
    super.key,
    required this.availableWidth,
    required this.format,
    required this.supportedFormats,
    required this.enabled,
    required this.onChanged,
  });

  final double availableWidth;
  final EqShareFormat format;
  final Set<EqShareFormat>? supportedFormats;
  final bool enabled;
  final ValueChanged<EqShareFormat> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final choices = {
      EqShareFormat.story9By16: (l10n.reportShareStoryFormat, '9:16'),
      EqShareFormat.information4By5: (l10n.reportSharePostFormat, '4:5'),
      EqShareFormat.landscape16By9: (l10n.reportShareLandscapeFormat, '16:9'),
    };
    final supported = supportedFormats;
    if (supported != null && supported.isNotEmpty) {
      choices.removeWhere((key, _) => !supported.contains(key));
    }
    final widest = widestEarthquakeShareLabel(
      context,
      theme.textTheme.labelLarge!,
      choices.values.expand((pair) => [pair.$1, pair.$2]),
    );
    // Connected buttons have a 2 dp seam and fully round outer ends. Keep
    // the same order and selection affordance when the group turns vertical.
    const gap = AppSpacing.xs / 2;
    final cellWidth =
        (availableWidth - gap * (choices.length - 1)) / choices.length;
    final stacked = cellWidth < widest + 2 * AppSpacing.sm;
    const inner = Radius.circular(AppRadius.sm);
    final outer = Radius.circular(
      stacked ? kMinInteractiveDimension / 2 : kMinInteractiveDimension,
    );

    Widget option(EqShareFormat choice, String label, String ratio) {
      final selected = choice == format;
      final interactive = enabled && supported?.contains(choice) == true;
      final foreground = selected ? colors.onPrimary : colors.onSurfaceVariant;
      final color = interactive
          ? foreground
          : colors.onSurface.withValues(alpha: 0.38);
      final start = choices.keys.first == choice ? outer : inner;
      final end = choices.keys.last == choice ? outer : inner;
      final corners = stacked
          ? BorderRadius.vertical(top: start, bottom: end)
          : BorderRadiusDirectional.horizontal(start: start, end: end);
      final name = Text(
        label,
        textAlign: stacked ? TextAlign.start : TextAlign.center,
        style: theme.textTheme.labelLarge!.copyWith(color: color),
      );
      final value = Text(
        ratio,
        style: theme.textTheme.labelMedium!.copyWith(color: color),
      );
      return FilledButton.tonal(
        style:
            FilledButton.styleFrom(
              backgroundColor: selected
                  ? colors.primary
                  : colors.surfaceContainerHighest,
              foregroundColor: foreground,
              disabledBackgroundColor: selected
                  ? colors.surfaceContainerHighest
                  : colors.surfaceContainer,
              padding: EdgeInsets.symmetric(
                horizontal: stacked ? AppSpacing.lg : AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              minimumSize: const Size.square(kMinInteractiveDimension),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
              // Change the surface and its foreground on the same frame.
              animationDuration: Duration.zero,
            ).copyWith(
              shape: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const RoundedRectangleBorder(
                    borderRadius: AppRadius.medium,
                  );
                }
                return selected
                    ? const StadiumBorder()
                    : RoundedRectangleBorder(borderRadius: corners);
              }),
            ),
        onPressed: interactive ? () => onChanged(choice) : null,
        child: Semantics(
          selected: selected,
          inMutuallyExclusiveGroup: true,
          excludeSemantics: true,
          label: label,
          value: ratio,
          child: stacked
              ? Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Expanded(child: name),
                    value,
                  ],
                )
              : Column(mainAxisSize: MainAxisSize.min, children: [name, value]),
        ),
      );
    }

    final buttons = [
      for (final MapEntry(key: choice, value: (label, ratio))
          in choices.entries)
        option(choice, label, ratio),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.reportShareFormat,
      child: stacked
          ? Column(spacing: gap, children: buttons)
          : Row(
              spacing: gap,
              children: [for (final button in buttons) Expanded(child: button)],
            ),
    );
  }
}
