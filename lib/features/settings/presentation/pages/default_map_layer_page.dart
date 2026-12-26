/// Settings: how the Map tab opens — its default overlay (also drives bottom-nav
/// chrome) and whether every entry re-frames Taiwan.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/layers/default_map_layer_ui.dart';
import 'package:dpip/shared/map/layers/map_layer_category.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-screen list of map overlays — the active choice carries a trailing
/// check; tapping one updates [DefaultMapLayerController] (nav icon/label +
/// next map open).
class DefaultMapLayerPage extends StatelessWidget {
  const DefaultMapLayerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<DefaultMapLayerController>();
    final current = controller.layer;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.defaultMapLayerSettings)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Text(
              l10n.defaultMapLayerSubtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          // Above the list, not in it: it is the other half of how the Map
          // tab opens — where the camera starts, beside what is drawn.
          SwitchListTile(
            secondary: const Icon(Icons.center_focus_strong_outlined),
            title: Text(l10n.mapRecenterTaiwanTitle),
            subtitle: Text(l10n.mapRecenterTaiwanSubtitle),
            value: controller.recentersOnTaiwan,
            onChanged: controller.setRecentersOnTaiwan,
          ),
          for (final category in MapLayerCategory.values) ...[
            SectionHeader(categoryLabel(category, l10n)),
            for (final layer in DefaultMapLayer.values)
              if (categoryOf(layer.id) == category)
                ListTile(
                  leading: Icon(layer.icon),
                  title: Text(layer.label(l10n)),
                  trailing: current == layer
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => controller.setLayer(layer),
                ),
          ],
        ],
      ),
    );
  }
}
