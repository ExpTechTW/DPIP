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
    required this.format,
    required this.supportedFormats,
    required this.appearanceOverride,
    required this.mode,
    required this.showsMap,
    required this.enabled,
    required this.onFormatChanged,
    required this.onAppearanceChanged,
    required this.onModeChanged,
  });

  final EqShareFormat format;
  final Set<EqShareFormat>? supportedFormats;
  final EqTheme? appearanceOverride;
  final EqMapMode mode;
  final bool showsMap;
  final bool enabled;
  final ValueChanged<EqShareFormat> onFormatChanged;
  final ValueChanged<EqTheme?> onAppearanceChanged;
  final ValueChanged<EqMapMode> onModeChanged;

  @override
  State<EarthquakeShareCustomization> createState() =>
      _EarthquakeShareCustomizationState();
}

typedef _MenuChoice = ({String label, Widget icon});

class _EarthquakeShareCustomizationState
    extends State<EarthquakeShareCustomization> {
  static String _ratioLabel(EqShareFormat format) => switch (format) {
    EqShareFormat.landscape16By9 => '16:9',
    EqShareFormat.information4By5 => '4:5',
    EqShareFormat.story9By16 => '9:16',
  };

  final _menus = MenuController();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final formats = widget.supportedFormats ?? const <EqShareFormat>{};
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
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                _SettingMenu<EqShareFormat>(
                  icon: Icons.aspect_ratio_outlined,
                  label: l10n.reportShareFormat,
                  value: _ratioLabel(widget.format),
                  current: widget.format,
                  enabled: widget.enabled && formats.isNotEmpty,
                  choices: {
                    for (final format in formats)
                      format: (
                        label: _ratioLabel(format),
                        icon: _AspectRatioIcon(format: format),
                      ),
                  },
                  onChanged: widget.onFormatChanged,
                ),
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
                  choices: {
                    for (final mode in EqMapMode.values) mode: modeChoice(mode),
                  },
                  onChanged: widget.onModeChanged,
                ),
              ],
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

class _AspectRatioIcon extends StatelessWidget {
  const _AspectRatioIcon({required this.format});

  final EqShareFormat format;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: IconTheme.of(context).size,
    child: Center(
      child: AspectRatio(
        aspectRatio: format.width / format.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ),
  );
}
