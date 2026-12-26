import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_sheet_frame.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the list of every node the radio has heard.
Future<void> showMeshNodeListSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _NodeSheet(),
    );

/// Everything the radio has heard, online first.
class _NodeSheet extends StatelessWidget {
  const _NodeSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    // The store directly, not the chat controller: this sheet is the surface
    // that genuinely follows every packet, and it alone pays for that.
    final store = context.watch<MeshNodeStore>();
    final nodes = store.nodes;

    return MeshSheetFrame(
      title: l10n.meshtasticNodes,
      trailing: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.md),
        child: Text(
          '${nodes.length}',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
      children: [
        if (nodes.isEmpty)
          EmptyView(icon: Icons.hub_outlined, message: l10n.meshtasticNoNodes)
        else
          for (final node in nodes)
            ListTile(
              leading: Icon(
                // Derived from `lastHeard`, not the flag the node was stored
                // with: a node saved as online yesterday is not online now.
                store.isOnline(node) ? Icons.circle : Icons.circle_outlined,
                size: 12,
                color: store.isOnline(node) ? colors.primary : colors.outline,
              ),
              title: Text(node.displayName),
              subtitle: Text(_nodeDetail(node)),
            ),
      ],
    );
  }

  // l10n-ignore: node id / battery / SNR readouts, not prose
  String _nodeDetail(MeshNode node) => [
    '0x${node.num.toRadixString(16)}',
    if (node.batteryLevel != null) '${node.batteryLevel}%',
    if (node.snr != 0) 'SNR ${node.snr.toStringAsFixed(1)}',
  ].join(' · ');
}
