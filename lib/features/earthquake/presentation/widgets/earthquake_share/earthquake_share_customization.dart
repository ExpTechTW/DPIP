import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_label_width.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_setting_menu.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:material_ui/material_ui.dart';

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

class _EarthquakeShareCustomizationState
    extends State<EarthquakeShareCustomization> {
  final _menus = MenuController();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    EarthquakeShareMenuChoice appearanceChoice(EqTheme? appearance) =>
        switch (appearance) {
          null => (
            label: l10n.reportShareFollowApp,
            icon: const Icon(Icons.brightness_6_rounded),
          ),
          EqTheme.light => (
            label: l10n.themeLight,
            icon: const Icon(Icons.light_mode_rounded),
          ),
          EqTheme.dark => (
            label: l10n.themeDark,
            icon: const Icon(Icons.dark_mode_rounded),
          ),
        };
    EarthquakeShareMenuChoice modeChoice(EqMapMode mode) => switch (mode) {
      EqMapMode.cluster => (
        label: l10n.reportShareCluster,
        icon: const Icon(Icons.scatter_plot_rounded),
      ),
      EqMapMode.stations => (
        label: l10n.reportShareStations,
        icon: const Icon(Icons.place_rounded),
      ),
      EqMapMode.towns => (
        label: l10n.reportShareTowns,
        icon: const Icon(Icons.grid_on_rounded),
      ),
    };

    // Size both slots from every possible value, including the disabled
    // no-map state. Changing the selection must not change the row layout.
    final widest = widestEarthquakeShareLabel(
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
        widest + EarthquakeShareSettingMenu.chromeWidth;
    final menus = [
      EarthquakeShareSettingMenu<EqTheme?>(
        icon: Icons.brightness_6_rounded,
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
      EarthquakeShareSettingMenu<EqMapMode>(
        icon: Icons.map_rounded,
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
