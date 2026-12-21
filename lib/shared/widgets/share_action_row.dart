import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// An ordered set of sharing controls, wrapping as the labels grow.
class ShareActionRow extends StatelessWidget {
  const ShareActionRow({super.key, required this.actions, this.availableWidth});

  final List<ShareActionButton> actions;

  /// The content width, if already known by the parent. This lets a scroll
  /// layout measure the action row at that width before giving it a height.
  final double? availableWidth;

  static const _minWidth = AppSpacing.xxl * 2;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.labelMedium!;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    final preferredWidths = <double>[];
    try {
      for (final action in actions) {
        painter.text = TextSpan(text: action.label, style: style);
        painter.layout();
        final width = painter.width.ceilToDouble() + 2 * AppSpacing.xs;
        preferredWidths.add(math.max(_minWidth, width));
      }
    } finally {
      painter.dispose();
    }

    final preferredWidth = preferredWidths.reduce(math.max);
    Widget layout(double width) {
      final spacing =
          width >=
              actions.length * preferredWidth +
                  (actions.length - 1) * AppSpacing.md
          ? AppSpacing.md
          : AppSpacing.sm;
      final fitsAll =
          width >=
          actions.length * preferredWidth + (actions.length - 1) * spacing;
      final columns = fitsAll
          ? actions.length
          : width >= 2 * _minWidth + spacing
          ? 2
          : 1;
      final availableWidth = width - (columns - 1) * spacing;
      final cellWidth = availableWidth / columns;
      final columnWidths = List.filled(columns, cellWidth);
      if (!fitsAll && columns == 2) {
        // Keep columns aligned while letting a longer label borrow space
        // from a shorter one. If both need the space, let the text wrap.
        final preferred = List.filled(columns, _minWidth);
        for (final (index, width) in preferredWidths.indexed) {
          final column = index % columns;
          preferred[column] = math.max(preferred[column], width);
        }
        final rightRoom = math.max(0.0, cellWidth - preferred[1]);
        final leftRoom = math.max(0.0, cellWidth - preferred[0]);
        final leftNeed = math.max(0.0, preferred[0] - cellWidth);
        final rightNeed = math.max(0.0, preferred[1] - cellWidth);
        final shift =
            math.min(leftNeed, rightRoom) - math.min(rightNeed, leftRoom);
        columnWidths[0] += shift;
        columnWidths[1] -= shift;
      }
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: spacing,
        runSpacing: AppSpacing.sm,
        children: [
          for (final (index, action) in actions.indexed)
            SizedBox(
              width: columnWidths[index % columns].floorToDouble(),
              child: action,
            ),
        ],
      );
    }

    if (availableWidth case final width?) return layout(width);
    return LayoutBuilder(
      builder: (_, constraints) => layout(constraints.maxWidth),
    );
  }
}

/// One touch, keyboard and accessibility target for the circle and its label.
class ShareActionButton extends StatelessWidget {
  const ShareActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.accessibilityLabel,
    this.hint,
    this.progressLabel,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? accessibilityLabel;
  final String? hint;
  final String? progressLabel;
  final bool primary;

  static const double _diameter = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = onPressed != null;
    final emphasized = primary && enabled;
    final iconColor = emphasized
        ? colors.onPrimary
        : enabled
        ? colors.onSurfaceVariant
        : colors.outline;
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Ink(
          width: _diameter,
          height: _diameter,
          decoration: ShapeDecoration(
            color: emphasized
                ? colors.primary
                : enabled
                ? colors.surfaceContainerHighest
                : colors.surfaceContainerHigh,
            shape: const CircleBorder(),
          ),
          child: Center(
            child: progressLabel == null
                ? Icon(icon, size: AppSpacing.xl, color: iconColor)
                : reduced
                ? Icon(Icons.hourglass_empty, color: colors.primary)
                : SizedBox.square(
                    dimension: AppSpacing.xl,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primary,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium!.copyWith(
            color: enabled ? colors.onSurface : colors.onSurfaceVariant,
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: accessibilityLabel ?? label,
      hint: hint,
      value: progressLabel,
      child: Material(
        type: MaterialType.transparency,
        child: _ShareActionInkWell(
          onTap: onPressed,
          overlayColor: IconButton.styleFrom(foregroundColor: iconColor)
              .overlayColor,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: !enabled && hint != null
                  ? Tooltip(
                      message: hint,
                      excludeFromSemantics: true,
                      child: content,
                    )
                  : content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Keep the whole cell interactive. Only the ink uses the top-centered
/// circle, even when the pointer starts on a wrapped label below it.
class _ShareActionInkWell extends InkWell {
  const _ShareActionInkWell({
    required super.onTap,
    required super.overlayColor,
    required super.child,
  }) : super(customBorder: const CircleBorder());

  @override
  RectCallback getRectCallback(RenderBox referenceBox) =>
      () => Alignment.topCenter.inscribe(
        const Size.square(ShareActionButton._diameter),
        Offset.zero & referenceBox.size,
      );
}
