import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One entry of a setting menu.
typedef EarthquakeShareMenuChoice = ({String label, Widget icon});

/// A pill that shows the current value of one share setting and opens a menu
/// with its choices.
class EarthquakeShareSettingMenu<T> extends StatefulWidget {
  const EarthquakeShareSettingMenu({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.current,
    required this.enabled,
    required this.choices,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String value;
  final T current;
  final bool enabled;
  final Map<T, EarthquakeShareMenuChoice> choices;
  final ValueChanged<T> onChanged;

  /// The width of the button around its label.
  static const double chromeWidth =
      _EarthquakeShareSettingMenuState._leadingSize +
      _EarthquakeShareSettingMenuState._chevronSize +
      2 * AppSpacing.xs +
      2 * AppSpacing.sm;

  @override
  State<EarthquakeShareSettingMenu<T>> createState() =>
      _EarthquakeShareSettingMenuState<T>();
}

class _EarthquakeShareSettingMenuState<T>
    extends State<EarthquakeShareSettingMenu<T>> {
  static const _leadingSize = 18.0;
  static const _chevronSize = 16.0;
  static const _pillHeight = 38.0;
  static const _minMenuWidth = 128.0;
  static const _maxMenuWidth = 288.0;
  static const _menuPadding = EdgeInsets.symmetric(vertical: AppSpacing.xs);
  static const _itemPadding = EdgeInsets.symmetric(
    horizontal: AppSpacing.md,
    vertical: AppSpacing.sm,
  );
  static const _itemGap = AppSpacing.sm;
  static const _anchorGap = AppSpacing.xs;

  final _focus = FocusNode();
  ({bool above, Size size, double horizontalOffset})? _placement;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final itemTextStyle = theme.textTheme.labelLarge!;
    final media = MediaQuery.of(context);
    final appHighContrast = context.select<DisplaySettings?, bool>(
      (display) => display?.contrast == ContrastStep.high,
    );
    final highContrast = media.highContrast || appHighContrast;
    // The sheet's SafeArea has already removed its insets from the local
    // MediaQuery, while MenuAnchor positions its panel in overlay coordinates.
    final overlayMedia = MediaQuery.of(Overlay.of(context).context);
    final safeWidth =
        overlayMedia.size.width -
        overlayMedia.padding.horizontal -
        overlayMedia.viewInsets.horizontal;
    final safeHeight =
        overlayMedia.size.height -
        overlayMedia.padding.vertical -
        overlayMedia.viewInsets.vertical;
    final maxWidth = math.max(
      0.0,
      math.min(_maxMenuWidth, safeWidth - AppSpacing.lg),
    );
    final maxHeight = math.max(0.0, safeHeight - AppSpacing.lg);
    final placement = _placement;
    final width = math.min(placement?.size.width ?? _minMenuWidth, maxWidth);
    final menuHeight = math.min(placement?.size.height ?? maxHeight, maxHeight);
    return MediaQuery(
      data: media.copyWith(
        padding: overlayMedia.padding,
        viewInsets: overlayMedia.viewInsets,
        viewPadding: overlayMedia.viewPadding,
      ),
      child: MenuAnchor(
        childFocusNode: _focus,
        consumeOutsideTap: true,
        crossAxisUnconstrained: false,
        alignmentOffset: Offset(
          placement?.horizontalOffset ?? 0,
          placement?.above == true ? -menuHeight - _anchorGap : _anchorGap,
        ),
        style: MenuStyle(
          alignment: placement?.above == true
              ? AlignmentDirectional.topStart
              : AlignmentDirectional.bottomStart,
          backgroundColor: WidgetStatePropertyAll(colors.surfaceContainer),
          elevation: const WidgetStatePropertyAll(1),
          shadowColor: WidgetStatePropertyAll(
            colors.shadow.withValues(alpha: 0.20),
          ),
          side: WidgetStatePropertyAll(
            highContrast ? BorderSide(color: colors.outline) : BorderSide.none,
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.small),
          ),
          padding: const WidgetStatePropertyAll(_menuPadding),
          minimumSize: WidgetStatePropertyAll(Size(width, 0)),
          maximumSize: WidgetStatePropertyAll(Size(width, menuHeight)),
          visualDensity: VisualDensity.standard,
        ),
        menuChildren: [
          for (final entry in widget.choices.entries)
            MergeSemantics(
              child: Semantics(
                selected: entry.key == widget.current,
                child: MenuItemButton(
                  autofocus: entry.key == widget.current,
                  onPressed: widget.enabled
                      ? () {
                          if (entry.key != widget.current) {
                            widget.onChanged(entry.key);
                          }
                        }
                      : null,
                  style: MenuItemButton.styleFrom(
                    padding: _itemPadding,
                    minimumSize: const Size(0, kMinInteractiveDimension),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    children: [
                      IconTheme.merge(
                        data: const IconThemeData(size: _leadingSize),
                        child: entry.value.icon,
                      ),
                      const SizedBox(width: _itemGap),
                      Expanded(
                        child: Text(entry.value.label, style: itemTextStyle),
                      ),
                      const SizedBox(width: _itemGap),
                      SizedBox.square(
                        dimension: _leadingSize,
                        child: entry.key == widget.current
                            ? Icon(
                                Icons.check_rounded,
                                size: _leadingSize,
                                color: colors.primary,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        builder: (context, controller, _) => FilledButton(
          focusNode: _focus,
          onPressed: widget.enabled
              ? () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    _openMenu(
                      context,
                      controller,
                      overlayMedia,
                      _preferredMenuSize(context, maxWidth, itemTextStyle),
                    );
                  }
                }
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: controller.isOpen
                ? colors.secondaryContainer
                : colors.surfaceContainerHighest,
            disabledForegroundColor: colors.onSurfaceVariant,
            foregroundColor: controller.isOpen
                ? colors.onSecondaryContainer
                : colors.onSurface,
            textStyle: theme.textTheme.labelMedium,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            minimumSize: const Size(kMinInteractiveDimension, _pillHeight),
            tapTargetSize: MaterialTapTargetSize.padded,
            visualDensity: VisualDensity.standard,
            animationDuration: Duration.zero,
            shape: const StadiumBorder(),
          ),
          child: Semantics(
            label: widget.label,
            value: widget.value,
            expanded: widget.enabled ? controller.isOpen : null,
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.xs,
              children: [
                Icon(widget.icon, size: _leadingSize),
                Flexible(child: Text(widget.value)),
                if (widget.enabled)
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: _chevronSize,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openMenu(
    BuildContext context,
    MenuController controller,
    MediaQueryData viewport,
    Size preferredSize,
  ) {
    final Size(:width, height: preferredHeight) = preferredSize;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final anchor = context.findRenderObject()! as RenderBox;
    final origin = anchor.localToGlobal(Offset.zero, ancestor: overlay);
    final top = origin.dy;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final left = ltr ? origin.dx : origin.dx + anchor.size.width - width;
    final minLeft =
        viewport.padding.left + viewport.viewInsets.left + AppSpacing.sm;
    final maxLeft =
        overlay.size.width -
        viewport.padding.right -
        viewport.viewInsets.right -
        AppSpacing.sm -
        width;
    final offset = math.max(minLeft, math.min(left, maxLeft)) - left;
    final above = top - viewport.padding.top - viewport.viewInsets.top;
    final below =
        overlay.size.height -
        viewport.padding.bottom -
        viewport.viewInsets.bottom -
        top -
        anchor.size.height;
    // Keep the panel clear of its trigger in short viewports. MenuAnchor
    // scrolls its items when neither side can show the whole panel.
    final openAbove =
        above >= preferredHeight + _anchorGap ||
        (below < preferredHeight + _anchorGap && above >= below);
    final available = (openAbove ? above : below) - _anchorGap;
    setState(() {
      _placement = (
        above: openAbove,
        size: Size(width, math.max(0.0, math.min(available, preferredHeight))),
        horizontalOffset: ltr ? offset : -offset,
      );
    });
    controller.open();
  }

  Size _preferredMenuSize(
    BuildContext context,
    double maxWidth,
    TextStyle style,
  ) {
    // Reserve both icon slots so the selected check never changes the width.
    final nonTextWidth =
        _itemPadding.horizontal + 2 * (_leadingSize + _itemGap);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    try {
      var contentWidth = 0.0;
      for (final choice in widget.choices.values) {
        painter.text = TextSpan(text: choice.label, style: style);
        painter.layout();
        contentWidth = math.max(contentWidth, painter.width);
      }
      final width = math.min(
        maxWidth,
        math.max(_minMenuWidth, (contentWidth + nonTextWidth).ceilToDouble()),
      );
      final textWidth = math.max(0.0, width - nonTextWidth);

      // Use the final width to account for wrapped choices above the anchor.
      var height = _menuPadding.vertical;
      for (final choice in widget.choices.values) {
        painter.text = TextSpan(text: choice.label, style: style);
        painter.layout(maxWidth: textWidth);
        height += math.max(
          kMinInteractiveDimension,
          painter.height + _itemPadding.vertical,
        );
      }
      return Size(width, height);
    } finally {
      painter.dispose();
    }
  }
}
