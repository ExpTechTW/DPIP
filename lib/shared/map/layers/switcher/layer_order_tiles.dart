/// The rows of the layer-order editor: a category, and a layer in it.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/layers/map_layer_category.dart';
import 'package:dpip/shared/map/layers/switcher/layer_row_card.dart';
import 'package:material_ui/material_ui.dart';

/// One row of the level-1 category list. Dragging reorders the categories;
/// tapping opens the level-2 layer list (order + visibility).
class CategoryOrderTile extends StatelessWidget {
  const CategoryOrderTile({
    super.key,
    required this.category,
    required this.index,
    required this.onTap,
  });

  final MapLayerCategory category;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayerRowCard(
      onTap: onTap,
      children: [
        Expanded(
          child: Text(
            categoryLabel(category, AppLocalizations.of(context)),
            style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
          ),
        ),
        Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        ReorderableDragStartListener(
          index: index,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.drag_handle),
          ),
        ),
      ],
    );
  }
}

/// One row of the reorder editor: layer identity on the left, an eye toggle
/// (shown/hidden) and a drag handle on the right.
class LayerOrderTile extends StatelessWidget {
  const LayerOrderTile({
    super.key,
    required this.layer,
    required this.index,
    required this.hidden,
    required this.canHide,
    required this.onToggleVisibility,
  });

  final MapLayer layer;
  final int index;

  /// Whether this layer is currently hidden from the picker.
  final bool hidden;

  /// Whether hiding is allowed right now — false for the last visible layer.
  final bool canHide;
  final VoidCallback onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    // The row looks identical whether the layer is hidden or not — no dimming,
    // no cross-fade — so pressing the eye never makes anything appear to
    // vanish. The eye itself is the only state indicator.
    return LayerRowCard(
      children: [
        Icon(layer.icon, color: colors.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            layer.label(context),
            style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: hidden ? l10n.mapLayerShow : l10n.mapLayerHide,
          // Same color in both states — `outlineVariant` (meant for
          // faint dividers) made the icon nearly invisible against the
          // tile the moment `hidden` flipped true, so tapping it looked
          // like the icon itself vanished. The row already says the
          // glyph swap alone should carry the state.
          color: colors.onSurfaceVariant,
          // No press overlay: this button's only feedback is the icon
          // itself swapping between the two glyphs, so a translucent
          // state layer on top would just look like a second, competing
          // signal for the same tap.
          style: IconButton.styleFrom(overlayColor: Colors.transparent),
          onPressed: canHide ? onToggleVisibility : null,
          icon: Icon(hidden ? Icons.visibility_off : Icons.visibility),
        ),
        ReorderableDragStartListener(
          index: index,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.drag_handle),
          ),
        ),
      ],
    );
  }
}
