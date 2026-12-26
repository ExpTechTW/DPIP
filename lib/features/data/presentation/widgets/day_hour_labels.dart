import 'package:material_ui/material_ui.dart';

/// The clock under a day curve, from midnight to midnight. A function, not a
/// widget, so that a card's tree is the one it would write out by hand.
Widget buildDayHourLabels(ThemeData theme) => Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
    for (final tick in const ['00:00', '06:00', '12:00', '18:00', '24:00'])
      Text(
        tick,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
  ],
);
