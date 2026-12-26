import 'package:dpip/app/theme/app_radius.dart';
import 'package:material_ui/material_ui.dart';

/// The fill every neutral card on the More page shares.
Color moreCardSurface(ColorScheme colors) =>
    colors.brightness == Brightness.dark
    ? colors.surfaceContainer
    : colors.surfaceContainerLow;

BorderSide _cardBorderSide(ColorScheme colors) => BorderSide(
  color: colors.outlineVariant.withValues(
    alpha: colors.brightness == Brightness.dark ? 0.34 : 0.52,
  ),
  width: 0.8,
);

/// The rounded outline every card on the More page shares; [borderColor] swaps
/// the neutral hairline for a tinted one.
ShapeBorder moreCardShape(ColorScheme colors, {Color? borderColor}) =>
    RoundedRectangleBorder(
      borderRadius: AppRadius.large,
      side: borderColor == null
          ? _cardBorderSide(colors)
          : BorderSide(color: borderColor, width: 0.8),
    );
