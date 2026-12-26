/// The home header's layout on a sheet that is not full-screen.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/home/presentation/widgets/sheet_header/header_content.dart';
import 'package:dpip/features/home/presentation/widgets/sheet_header/manual_location_hint.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The compact layout: the name, and one row with the condition and the
/// temperature on the left, precipitation and humidity on the right.
///
/// A function, not a widget, so that the header's own build context is the one
/// everything in it reads.
Widget buildCollapsedHomeHeader(
  BuildContext context,
  HomeHeaderContent content,
) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);

  return Padding(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The style here eases the name between its two sizes. Its colour
        // is set on the text itself: left in this style it would be eased a
        // second time, towards a target that is itself moving, and the name
        // would trail every other ink in the header.
        AnimatedDefaultTextStyle(
          duration: AppMotion.medium,
          curve: Curves.easeOutCubic,
          style: content.nameStyle ?? const TextStyle(),
          child: Text(
            content.areaName,
            style: TextStyle(color: content.foreground),
          ),
        ),
        if (content.manualLocation) ...[
          const SizedBox(height: AppSpacing.xs),
          ManualLocationHint(color: content.secondary, expanded: false),
        ],
        if (content.realtime case final current?) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            HomeHeaderContent.observationLine(l10n, current),
            style: theme.textTheme.labelSmall?.copyWith(
              color: content.secondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (!content.nationwide) ...[
          const SizedBox(height: AppSpacing.md),
          if (content.currentUnavailable)
            Row(
              children: [
                Icon(
                  Icons.location_off_outlined,
                  size: 20,
                  color: content.secondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.regionCurrentUnavailable,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: content.secondary,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Left half — condition icon + temperature.
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        content.conditionIcon,
                        size: 36,
                        color: content.foreground,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: content.temperatureText,
                                  style: content.tempStyle,
                                ),
                                TextSpan(text: '°C', style: content.unitStyle),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                // Right half — precipitation and humidity side by side so
                // the collapsed weather band stays one row tall.
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _Metric(
                          label: l10n.weatherPrecipitation,
                          value: content.rainText,
                          foreground: content.foreground,
                          secondary: content.secondary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _Metric(
                          label: l10n.weatherHumidity,
                          value: content.humidityText,
                          foreground: content.foreground,
                          secondary: content.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ],
    ),
  );
}

/// A small label over a prominent value (e.g. "Precipitation" / "0.0 mm").
class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.foreground,
    required this.secondary,
  });

  final String label;
  final String value;
  final Color foreground;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: secondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
