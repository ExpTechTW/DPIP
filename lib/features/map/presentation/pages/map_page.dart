/// Full-screen map tab — assembles overlay layers for [MapScaffold].
library;

import 'package:dpip/core/settings/default_map_layer.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/features/map/presentation/map_layers.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-screen map tab.
///
/// Just business logic now: it names the layers this surface offers and hands
/// them to [MapScaffold], which owns the map, the layer switcher, and the
/// timeline. Adding a layer is one more entry in [buildMapLayers].
///
/// The initial overlay comes from [DefaultMapLayerController]; a [ValueKey] on
/// the scaffold remounts when that preference changes so the new default wins.
/// The key is keyed on the *preference*, not on visibility — hiding the
/// currently-open layer must not remount the whole scaffold (that would close
/// any sheet open above it, such as the layer-order editor the hide was just
/// tapped from). A hidden layer drops out of the picker's list entirely — the
/// order editor's eye toggle is the only way to offer it again. A hide that
/// removes the on-screen layer mid-session is handled by [MapScaffold] itself,
/// which watches [MapLayerVisibilityController] directly and falls back in
/// place.
class MapPage extends StatefulWidget {
  const MapPage({super.key});

  /// Shell branch index of the map tab — [BaseMap] pauses its native render
  /// loop while this tab is hidden.
  static const int tabIndex = 2;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  // Built once so each layer keeps its own MapLibre state across rebuilds.
  late final List<MapLayer> _layers = buildMapLayers(context);

  @override
  Widget build(BuildContext context) {
    final visibility = context.watch<MapLayerVisibilityController>();
    // The monitor demo no longer opens straight onto the monitor: speech and
    // its warning sound are scoped to a monitor the user is actually viewing,
    // so demo data must not silently change the active layer.
    final preferred = context.watch<DefaultMapLayerController>().layer;
    final meshEnabled = context.select<ExperimentalSettings, bool>(
      (s) => s.meshtasticEnabled,
    );
    final layers = offeredMapLayers(_layers, meshEnabled: meshEnabled);
    final initial = initialMapLayer(layers, preferred.id, visibility);
    return MapScaffold(
      // Keyed on the mesh switch as well: flipping it changes which layers
      // exist, and the scaffold resolves its active layer once, in State. A
      // remount is what makes an open mesh layer fall back instead of leaving
      // State driving a layer the surface no longer offers. (Hiding a layer
      // still must not remount — see the class doc.)
      key: ValueKey('${preferred.id}:$meshEnabled'),
      layers: layers,
      initialLayerId: initial.id,
      initialOsmEnabled: initial.id == DefaultMapLayer.dpm.id,
      tabIndex: MapPage.tabIndex,
    );
  }
}
