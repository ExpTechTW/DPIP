/// The card behind one row of the layer picker and of the order editor.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Lays [children] in a row on a tinted card, tappable when [onTap] is given.
class LayerRowCard extends StatelessWidget {
  const LayerRowCard({
    super.key,
    this.selected = false,
    this.onTap,
    required this.children,
  });

  /// Whether the card takes the selected tint.
  final bool selected;
  final VoidCallback? onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(children: children),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: selected
            ? colors.primaryContainer.withValues(alpha: 0.55)
            : colors.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: AppRadius.small,
        child: onTap == null
            ? row
            : InkWell(borderRadius: AppRadius.small, onTap: onTap, child: row),
      ),
    );
  }
}
