/// The editor that orders the map layers and hides them from the picker.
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
import 'package:dpip/shared/map/layers/switcher/layer_order_tiles.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Order editor for the layer picker — a fixed-height sheet (not a draggable
/// 拖盤), since it opens over the picker and two stacked drag sheets are
/// confusing.
///
/// Two levels, so a category's list is never mixed into the reorder list:
/// level 1 reorders the categories (persisted to `categoryOrder`), and tapping
/// a category opens level 2 to reorder just that category's layers (persisted
/// to `order`). Both are seeded from the controller resolved against the
/// surface's actual layers (`orderedLayers` / `orderedCategories`), so a layer
/// or category added after the order was saved shows up here — appended at the
/// bottom, ready to be dragged up. Every drop persists immediately; the reset
/// button clears both saved orders so the list falls back to the declared
/// order.
class LayerOrderSheet extends StatefulWidget {
  const LayerOrderSheet({
    super.key,
    required this.layers,
    required this.controller,
    required this.visibility,
  });

  final List<MapLayer> layers;
  final MapLayerOrderController controller;
  final MapLayerVisibilityController visibility;

  @override
  State<LayerOrderSheet> createState() => _LayerOrderSheetState();
}

class _LayerOrderSheetState extends State<LayerOrderSheet> {
  // Category blocks — the category order plus each category's layer ids.
  late List<_Block> _blocks = _buildBlocks(
    widget.layers,
    widget.controller.order,
    widget.controller.categoryOrder,
  );

  /// The category whose layers are being edited; null shows the category list.
  MapLayerCategory? _editing;

  /// Navigation direction of the last level switch — drill-in slides the new
  /// list in from the right, going back mirrors it from the left.
  bool _drillingIn = true;

  /// Layer ids in current block order — what gets persisted.
  List<String> get _ids => [
    for (final block in _blocks)
      for (final id in block.ids) id,
  ];

  /// Category names in current block order — persisted alongside the ids.
  List<String> get _categoryIds => [
    for (final block in _blocks) block.category.name,
  ];

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    final editingBlock = editing == null ? null : _blockOf(editing);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: FrostedSurface(
          borderRadius: AppRadius.topSheet,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _header(context, editing),
              Flexible(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    // The page matching the current editing state is the one
                    // entering; it slides in from the right on a drill-in and
                    // from the left on the way back. The outgoing page runs
                    // the same tween reversed, so it exits toward the side
                    // the user came from.
                    final currentKey = ValueKey(
                      _editing == null
                          ? 'categories'
                          : 'layers-${_editing!.name}',
                    );
                    final incoming = child.key == currentKey;
                    final sign = _drillingIn ? 1.0 : -1.0;
                    return ClipRect(
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(incoming ? sign : -sign, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: editing == null
                      ? _categoryList(context)
                      : _layerList(context, editingBlock!),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The title and actions of the level being shown: reset on the category
  /// list, back on one category's layers.
  Widget _header(BuildContext context, MapLayerCategory? editing) {
    final closeButton = IconButton(
      icon: const Icon(Icons.close),
      tooltip: AppLocalizations.of(context).commonClose,
      onPressed: () => Navigator.of(context).pop(),
    );
    if (editing == null) {
      return CenteredSheetHeader(
        title: AppLocalizations.of(context).mapLayerOrderTitle,
        left: TextButton(
          onPressed: _isPristine() ? null : _reset,
          child: Text(AppLocalizations.of(context).mapLayerOrderReset),
        ),
        right: closeButton,
      );
    }
    return CenteredSheetHeader(
      title: categoryLabel(editing, AppLocalizations.of(context)),
      left: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => setState(() {
          _drillingIn = false;
          _editing = null;
        }),
      ),
      right: closeButton,
    );
  }

  Widget _categoryList(BuildContext context) {
    return ReorderableListView.builder(
      key: const ValueKey('categories'),
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      itemCount: _blocks.length,
      onReorderItem: _reorderCategory,
      itemBuilder: (context, index) {
        final block = _blocks[index];
        // Every category opens: the eye toggles live on level 2, so a
        // single-layer category (radar, typhoon, rts) must be drill-in-able
        // even though its reorder list holds exactly one row.
        return CategoryOrderTile(
          key: ValueKey('category-${block.category.name}'),
          category: block.category,
          index: index,
          onTap: () => setState(() {
            _drillingIn = true;
            _editing = block.category;
          }),
        );
      },
    );
  }

  Widget _layerList(BuildContext context, _Block block) {
    final l10n = AppLocalizations.of(context);
    final hideIds = _idsToHideAllIn(block);
    final showAllDisabled = block.ids.every(
      (id) => !widget.visibility.isHidden(id),
    );
    final hideAllDisabled = hideIds.every(widget.visibility.isHidden);
    return Column(
      key: ValueKey('layers-${block.category.name}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: showAllDisabled
                      ? null
                      : () => _showAllInCategory(block),
                  icon: const Icon(Icons.visibility, size: 18),
                  label: Text(l10n.mapLayerShowAll),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: hideAllDisabled
                      ? null
                      : () => _hideAllInCategory(block),
                  icon: const Icon(Icons.visibility_off, size: 18),
                  label: Text(l10n.mapLayerHideAll),
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: ReorderableListView.builder(
            key: ValueKey('layers-list-${block.category.name}'),
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            itemCount: block.ids.length,
            onReorderItem: (oldIndex, newIndex) =>
                _reorderLayer(block, oldIndex, newIndex),
            itemBuilder: (context, index) {
              final id = block.ids[index];
              final layer = widget.layers.firstWhere((layer) => layer.id == id);
              return LayerOrderTile(
                key: ValueKey(id),
                layer: layer,
                index: index,
                hidden: widget.visibility.isHidden(id),
                // Hiding must never leave the surface with nothing to show,
                // so the last visible layer's eye is disabled until another
                // one is shown again.
                canHide:
                    widget.visibility.isHidden(id) ||
                    widget.layers
                            .where((l) => !widget.visibility.isHidden(l.id))
                            .length >
                        1,
                onToggleVisibility: () => _toggleVisibility(layer),
              );
            },
          ),
        ),
      ],
    );
  }

  /// The ids in [block] that "hide all" would actually hide — every id in it,
  /// unless nothing outside this category is visible, in which case the
  /// first id stays exempt so the surface always has something to show.
  List<String> _idsToHideAllIn(_Block block) {
    final elsewhereVisible = widget.layers.any(
      (layer) =>
          categoryOf(layer.id) != block.category &&
          !widget.visibility.isHidden(layer.id),
    );
    return elsewhereVisible ? block.ids : block.ids.skip(1).toList();
  }

  /// Shows every layer in [block] as one write — never blocked, since
  /// showing more layers can't violate the "always something visible"
  /// invariant.
  void _showAllInCategory(_Block block) {
    setState(() {});
    unawaited(widget.visibility.setManyHidden(block.ids, hidden: false));
  }

  void _hideAllInCategory(_Block block) {
    setState(() {});
    unawaited(
      widget.visibility.setManyHidden(_idsToHideAllIn(block), hidden: true),
    );
  }

  void _reorderCategory(int oldIndex, int newIndex) {
    setState(() {
      final block = _blocks.removeAt(oldIndex);
      _blocks.insert(newIndex, block);
    });
    // Fire-and-forget: the next drop supersedes this write anyway, and the
    // picker below reads the controller's latest orders when it rebuilds.
    unawaited(widget.controller.setOrder(_ids));
    unawaited(widget.controller.setCategoryOrder(_categoryIds));
  }

  void _reorderLayer(_Block block, int oldIndex, int newIndex) {
    setState(() {
      final id = block.ids.removeAt(oldIndex);
      block.ids.insert(newIndex, id);
    });
    unawaited(widget.controller.setOrder(_ids));
  }

  /// Flips a layer's hidden state. The sheet rebuilds from its own [setState]
  /// — it does not listen to the controller — while the write itself is
  /// fire-and-forget: every drop/tap supersedes the previous one and the
  /// picker underneath reads the controller when it rebuilds.
  void _toggleVisibility(MapLayer layer) {
    setState(() {});
    unawaited(
      widget.visibility.setHidden(
        layer.id,
        hidden: !widget.visibility.isHidden(layer.id),
      ),
    );
  }

  void _reset() {
    setState(() {
      _blocks = _buildBlocks(widget.layers, const [], const []);
    });
    unawaited(widget.controller.reset());
  }

  bool _isPristine() {
    final defaults = _buildBlocks(widget.layers, const [], const []);
    final defaultIds = [
      for (final block in defaults)
        for (final id in block.ids) id,
    ];
    final defaultCategoryIds = [
      for (final block in defaults) block.category.name,
    ];
    return listEquals(_ids, defaultIds) &&
        listEquals(_categoryIds, defaultCategoryIds);
  }

  _Block? _blockOf(MapLayerCategory category) {
    for (final block in _blocks) {
      if (block.category == category) return block;
    }
    return null;
  }
}

/// One category block in the order editor — the header plus its layer ids.
class _Block {
  _Block(this.category, [List<String>? ids]) : ids = ids ?? [];

  final MapLayerCategory category;
  final List<String> ids;
}

/// Groups [layers] (in [order]'s relative sequence) by category, in
/// [categoryOrder]'s relative sequence — a block per non-empty group.
List<_Block> _buildBlocks(
  List<MapLayer> layers,
  List<String> order,
  List<String> categoryOrder,
) {
  final grouped = <MapLayerCategory, List<String>>{};
  for (final layer in orderedLayers(layers, order)) {
    grouped.putIfAbsent(categoryOf(layer.id), () => []).add(layer.id);
  }
  return [
    for (final category in orderedCategories(
      MapLayerCategory.values,
      categoryOrder,
    ))
      if (grouped[category] case final ids?) _Block(category, ids),
  ];
}
