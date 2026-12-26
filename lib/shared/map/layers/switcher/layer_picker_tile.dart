/// One layer in the picker's list.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/layers/switcher/layer_row_card.dart';
import 'package:material_ui/material_ui.dart';

/// Icon, name and subtitle of [layer], with a mark for the selected one.
class LayerPickerTile extends StatelessWidget {
  const LayerPickerTile({
    super.key,
    required this.layer,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final MapLayer layer;
  final bool selected;
  final ColorScheme colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayerRowCard(
      selected: selected,
      onTap: onTap,
      children: [
        Icon(
          layer.icon,
          color: selected ? colors.primary : colors.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                layer.label(context),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurface,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (layer.subtitle(context) case final subtitle?) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (selected)
          Icon(Icons.check_circle, color: colors.primary, size: 22)
        else
          Icon(Icons.circle_outlined, color: colors.outlineVariant, size: 22),
      ],
    );
  }
}
