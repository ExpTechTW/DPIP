/// The detailed OSM overlay's rows in the base-map menu.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_details_sheet.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_layer_groups.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:material_ui/material_ui.dart';

/// The street/building toggle plus a route to its detailed group switches.
class MapGsiOverlayControls extends StatelessWidget {
  const MapGsiOverlayControls({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GsiOverlayScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final navigatorContext = Navigator.of(context, rootNavigator: true).context;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MapMenuToggleRow(
            selected: controller.enabled,
            icon: Icons.apartment_outlined,
            title: l10n.mapOsmOverlay,
            subtitle: l10n.mapOsmOverlayHint,
            tooltip: l10n.mapOsmOverlayHint,
            onTap: () => controller.setEnabled(!controller.enabled),
          ),
          if (controller.enabled)
            _GsiDetailsRow(
              enabled: controller.enabledGroupCount,
              total: GsiLayerGroup.values.length,
              onPressed: () => _showDetails(navigatorContext, controller),
            ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context, GsiOverlayController controller) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => GsiDetailsSheet(controller: controller),
      ),
    );
  }
}

class _GsiDetailsRow extends StatelessWidget {
  const _GsiDetailsRow({
    required this.enabled,
    required this.total,
    required this.onPressed,
  });

  final int enabled;
  final int total;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return MenuItemButton(
      onPressed: onPressed,
      style: MapChipButton.rowStyle(Colors.transparent),
      child: SizedBox(
        width: MapMenuToggleRow.width,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.layers_outlined, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.mapOsmDetails),
                    Text(
                      l10n.mapOsmDetailsHint(enabled, total),
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
