import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Session-local controls for the current earthquake report PNG.
class EarthquakeShareCustomization extends StatefulWidget {
  const EarthquakeShareCustomization({
    super.key,
    required this.availableWidth,
    required this.appearanceOverride,
    required this.mode,
    required this.showsMap,
    required this.enabled,
    required this.onAppearanceChanged,
    required this.onModeChanged,
  });

  final double availableWidth;
  final EqTheme? appearanceOverride;
  final EqMapMode mode;
  final bool showsMap;
  final bool enabled;
  final ValueChanged<EqTheme?> onAppearanceChanged;
  final ValueChanged<EqMapMode> onModeChanged;

  @override
  State<EarthquakeShareCustomization> createState() =>
      _EarthquakeShareCustomizationState();
}

typedef _MenuChoice = ({String label, Widget icon});

class _EarthquakeShareCustomizationState
    extends State<EarthquakeShareCustomization> {
  final _menus = MenuController();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    _MenuChoice appearanceChoice(EqTheme? appearance) => switch (appearance) {
      null => (
        label: l10n.reportShareFollowApp,
        icon: const Icon(Icons.brightness_6_outlined),
      ),
      EqTheme.light => (
        label: l10n.themeLight,
        icon: const Icon(Icons.light_mode_outlined),
      ),
      EqTheme.dark => (
        label: l10n.themeDark,
        icon: const Icon(Icons.dark_mode_outlined),
      ),
    };
    _MenuChoice modeChoice(EqMapMode mode) => switch (mode) {
      EqMapMode.cluster => (
        label: l10n.reportShareCluster,
        icon: const Icon(Icons.scatter_plot_outlined),
      ),
      EqMapMode.stations => (
        label: l10n.reportShareStations,
        icon: const Icon(Icons.place_outlined),
      ),
      EqMapMode.towns => (
        label: l10n.reportShareTowns,
        icon: const Icon(Icons.grid_on_outlined),
      ),
    };

    // Size both slots from every possible value, including the disabled
    // no-map state. Changing the selection must not change the row layout.
    final widest = _widestLabel(
      context,
      Theme.of(context).textTheme.labelMedium!,
      [
        appearanceChoice(null).label,
        for (final theme in EqTheme.values) appearanceChoice(theme).label,
        for (final mode in EqMapMode.values) modeChoice(mode).label,
        l10n.reportShareNoMap,
      ],
    );
    final stacked =
        (widget.availableWidth - AppSpacing.sm) / 2 <
        widest + _SettingMenuState._chromeWidth;
    final menus = [
      _SettingMenu<EqTheme?>(
        icon: Icons.brightness_6_outlined,
        label: l10n.reportShareTheme,
        value: appearanceChoice(widget.appearanceOverride).label,
        current: widget.appearanceOverride,
        enabled: widget.enabled,
        choices: {
          null: appearanceChoice(null),
          for (final appearance in EqTheme.values)
            appearance: appearanceChoice(appearance),
        },
        onChanged: widget.onAppearanceChanged,
      ),
      _SettingMenu<EqMapMode>(
        icon: Icons.map_outlined,
        label: l10n.reportShareMapMode,
        value: widget.showsMap
            ? modeChoice(widget.mode).label
            : l10n.reportShareNoMap,
        current: widget.mode,
        enabled: widget.enabled && widget.showsMap,
        choices: {for (final mode in EqMapMode.values) mode: modeChoice(mode)},
        onChanged: widget.onModeChanged,
      ),
    ];

    return RawMenuAnchorGroup(
      controller: _menus,
      child: Builder(
        builder: (context) => PopScope(
          canPop: MenuController.maybeIsOpenOf(context) != true,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _menus.close();
          },
          child: Actions(
            actions: {DismissIntent: DismissMenuAction(controller: _menus)},
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.xs,
                    children: menus,
                  )
                : Row(
                    spacing: AppSpacing.sm,
                    children: [for (final menu in menus) Expanded(child: menu)],
                  ),
          ),
        ),
      ),
    );
  }
}

class _SettingMenu<T> extends StatefulWidget {
  const _SettingMenu({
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
  final Map<T, _MenuChoice> choices;
  final ValueChanged<T> onChanged;

  @override
  State<_SettingMenu<T>> createState() => _SettingMenuState<T>();
}

class _SettingMenuState<T> extends State<_SettingMenu<T>> {
  static const _leadingSize = 18.0;
  static const _chevronSize = 16.0;
  static const _chromeWidth =
      _leadingSize + _chevronSize + 2 * AppSpacing.xs + 2 * AppSpacing.sm;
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
                                Icons.check,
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
                  const Icon(Icons.keyboard_arrow_down, size: _chevronSize),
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

double _widestLabel(
  BuildContext context,
  TextStyle style,
  Iterable<String> labels,
) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  try {
    var widest = 0.0;
    for (final label in labels) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout();
      widest = math.max(widest, painter.width);
    }
    return widest.ceilToDouble();
  } finally {
    painter.dispose();
  }
}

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
    final widest = _widestLabel(
      context,
      theme.textTheme.labelLarge!,
      choices.values.expand((pair) => [pair.$1, pair.$2]),
    );
    final stacked =
        availableWidth / choices.length < widest + 2 * AppSpacing.xs;

    Widget option(EqShareFormat choice, String label, String ratio) {
      final selected = choice == format;
      final interactive = enabled && supported?.contains(choice) == true;
      final foreground = selected ? colors.primary : colors.onSurfaceVariant;
      final color = interactive
          ? foreground
          : colors.onSurface.withValues(alpha: 0.38);
      // The check and underline still identify the current export when
      // the toolbar is locked. Reserve primary for actionable choices.
      final mark = interactive ? colors.primary : colors.outline;
      final name = Text(
        label,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge!.copyWith(color: color),
      );
      final value = Text(
        ratio,
        style: theme.textTheme.labelMedium!.copyWith(color: color),
      );
      final icon = _AspectRatioIcon(
        format: choice,
        color: selected ? mark : color,
        checkColor: selected
            ? (interactive ? colors.onPrimary : colors.surface)
            : null,
      );
      final indicator = Container(
        height: stacked ? AppSpacing.xxl : AppSpacing.xs,
        width: stacked ? AppSpacing.xs : null,
        decoration: BoxDecoration(
          color: selected ? mark : null,
          borderRadius: AppRadius.small,
        ),
      );
      return TextButton(
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          padding: EdgeInsets.zero,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
          minimumSize: const Size.square(kMinInteractiveDimension),
          animationDuration: Duration.zero,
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
                    indicator,
                    icon,
                    Expanded(child: name),
                    value,
                    const SizedBox(width: AppSpacing.xs),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: AppSpacing.xs),
                    icon,
                    const SizedBox(height: AppSpacing.xs),
                    name,
                    value,
                    const SizedBox(height: AppSpacing.xs),
                    FractionallySizedBox(widthFactor: 0.7, child: indicator),
                  ],
                ),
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: stacked
            ? Column(children: buttons)
            : Row(
                children: [
                  for (final button in buttons) Expanded(child: button),
                ],
              ),
      ),
    );
  }
}

class _AspectRatioIcon extends StatelessWidget {
  const _AspectRatioIcon({
    required this.format,
    required this.color,
    required this.checkColor,
  });

  final EqShareFormat format;
  final Color color;
  final Color? checkColor;

  @override
  Widget build(BuildContext context) {
    final selected = checkColor != null;
    return SizedBox.square(
      dimension: AppSpacing.xxl,
      child: Center(
        child: AspectRatio(
          aspectRatio: format.width / format.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? color : null,
              borderRadius: BorderRadius.circular(AppSpacing.xs),
              border: selected ? null : Border.all(color: color, width: 2),
            ),
            child: selected
                ? Icon(Icons.check, color: checkColor, size: AppSpacing.lg)
                : null,
          ),
        ),
      ),
    );
  }
}
