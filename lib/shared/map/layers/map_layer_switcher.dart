/// The map control that picks which [MapLayer] is shown.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/map_layer_order_controller.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/layers/map_layer_category.dart';
import 'package:dpip/shared/map/layers/map_layer_order.dart';
import 'package:dpip/shared/map/layers/switcher/centered_sheet_header.dart';
import 'package:dpip/shared/map/layers/switcher/layer_order_sheet.dart';
import 'package:dpip/shared/map/layers/switcher/layer_picker_tile.dart';
import 'package:dpip/shared/map/layers/switcher/remembered_offset_list.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Frosted chip (active layer name) that opens a layer-picker drag sheet.
///
/// Choosing a different layer reports it via [onSelected]. Single source of the
/// layer-switch affordance so every map surface gets the same control.
class MapLayerSwitcher extends StatelessWidget {
  const MapLayerSwitcher({
    super.key,
    required this.layers,
    required this.active,
    required this.onSelected,
  });

  final List<MapLayer> layers;
  final MapLayer active;
  final ValueChanged<MapLayer> onSelected;

  static const double _initial = 0.55;
  static const double _min = 0.4;
  static const double _max = 0.92;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final label = active.label(context);
    return Tooltip(
      message: AppLocalizations.of(context).mapLayers,
      child: FrostedSurface(
        borderRadius: AppRadius.small,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadius.small,
            onTap: () => _pick(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.layers_outlined,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 168),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.expand_more,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final orderController = context.read<MapLayerOrderController>();
    final visibility = context.read<MapLayerVisibilityController>();
    // Owns restoring the sheet's own height when a remembered scroll offset
    // needs one — see [RememberedOffsetList]'s doc for why.
    final sheetController = DraggableScrollableController();
    final selected = await showModalBottomSheet<MapLayer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _pickerSheet(
        sheetContext,
        orderController: orderController,
        visibility: visibility,
        sheetController: sheetController,
      ),
    );
    sheetController.dispose();
    if (selected == null) return;
    // Same-id picks are not skipped: the scaffold's own handler knows its
    // *current* layer (post-fallback) and ignores true no-ops itself.
    onSelected(selected);
  }

  /// The drag sheet listing [layers] by category; a tap pops it with the layer.
  Widget _pickerSheet(
    BuildContext sheetContext, {
    required MapLayerOrderController orderController,
    required MapLayerVisibilityController visibility,
    required DraggableScrollableController sheetController,
  }) {
    final l10n = AppLocalizations.of(sheetContext);
    final theme = Theme.of(sheetContext);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
    return DraggableScrollableSheet(
      controller: sheetController,
      expand: false,
      initialChildSize: _initial,
      minChildSize: _min,
      maxChildSize: _max,
      snap: true,
      snapSizes: const [_initial, _max],
      builder: (context, scrollController) {
        return FrostedSurface(
          borderRadius: AppRadius.topSheet,
          child: Column(
            children: [
              const SheetGrabHandle(),
              CenteredSheetHeader(
                title: l10n.mapLayers,
                left: const SizedBox.shrink(),
                right: IconButton(
                  icon: const Icon(Icons.tune),
                  tooltip: l10n.mapLayerOrderTitle,
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _editOrder(sheetContext, orderController, visibility),
                ),
              ),
              Expanded(
                // Live-updates when the order editor above changes it, so
                // the picker reflects a reorder — or a hide — the moment
                // the editor closes back on top of it. A hidden layer is
                // dropped from this list entirely; the eye toggle in the
                // order editor is the only way back.
                child: ListenableBuilder(
                  listenable: Listenable.merge([orderController, visibility]),
                  builder: (context, _) {
                    final ordered = orderedLayers(
                      layers,
                      orderController.order,
                    ).where((layer) => !visibility.isHidden(layer.id)).toList();
                    final visibleCategories = {
                      for (final layer in ordered) categoryOf(layer.id),
                    };
                    final categories = orderedCategories(
                      MapLayerCategory.values,
                      orderController.categoryOrder,
                    ).where(visibleCategories.contains);
                    return RememberedOffsetList(
                      // Remembers scroll offset across separate openings
                      // of this sheet — picking a layer pops the sheet
                      // immediately (see onTap below), so without this the
                      // list snapped back to the top every time, forcing a
                      // re-scroll to reach a nearby, later option. Keyed
                      // by the layer set so different pickers (radar,
                      // satellite, …) each keep their own position.
                      storageKey:
                          'map-layer-switcher:${layers.map((l) => l.id).join(',')}',
                      scrollController: scrollController,
                      sheetController: sheetController,
                      expandedSize: _max,
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md + bottomInset,
                      ),
                      children: [
                        for (final category in categories) ...[
                          SectionHeader(categoryLabel(category, l10n)),
                          for (final layer in ordered)
                            if (categoryOf(layer.id) == category)
                              LayerPickerTile(
                                layer: layer,
                                selected: layer.id == active.id,
                                colors: colors,
                                onTap: () =>
                                    Navigator.of(sheetContext).pop(layer),
                              ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Opens the layer-order editor over the picker. Reordering persists to
  /// [orderController] on every drop, and the eye toggles persist to
  /// [visibility] immediately, so closing the editor (or the picker)
  /// never discards a change.
  Future<void> _editOrder(
    BuildContext sheetContext,
    MapLayerOrderController orderController,
    MapLayerVisibilityController visibility,
  ) async {
    await showModalBottomSheet<void>(
      context: sheetContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LayerOrderSheet(
        layers: layers,
        controller: orderController,
        visibility: visibility,
      ),
    );
  }
}
