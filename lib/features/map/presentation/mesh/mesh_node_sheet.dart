/// The draggable detail sheet for the Meshtastic node layer.
///
/// Same mechanics as the station sheet (and the typhoon panel before it):
/// bottom-aligned, `expand: false` so the map above stays tappable, and a key
/// remount to pop or collapse it. Sharing that skeleton is the point — a map
/// sheet the user has already learned to drag should not behave differently
/// just because this layer is newer.
///
/// It is always mounted, resting at its handle when nothing is selected, so
/// there is a permanent affordance saying "there is something to drag here".
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_trace_controller.dart';
import 'package:dpip/features/map/presentation/mesh/node_sheet/mesh_node_detail.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class MeshNodeSheet extends StatefulWidget {
  const MeshNodeSheet({
    super.key,
    required this.store,
    required this.selected,
    required this.selectionRevision,
    required this.routeState,
    required this.connected,
    required this.traceCooldown,
    required this.onTraceRoute,
    required this.onClose,
  });

  final MeshNodeStore store;

  /// The tapped node's number, or null.
  final ValueListenable<int?> selected;

  /// Bumped on every selecting tap, so re-tapping the same node re-pops a
  /// sheet the user collapsed.
  final ValueListenable<int> selectionRevision;

  /// Traceroute in flight or its latest result — what the trace button shows.
  final ValueListenable<MeshRouteState> routeState;

  /// Whether the radio is attached. A probe rides that link, so without it the
  /// button is disabled rather than offered and then failed.
  final ValueListenable<bool> connected;

  /// Seconds until the radio will accept another probe; 0 when free.
  final ValueListenable<int> traceCooldown;

  /// Sends a traceroute probe to the tapped node.
  final ValueChanged<int> onTraceRoute;

  final VoidCallback onClose;

  /// Collapsed peek height — also what the layer reports as its bottom chrome.
  ///
  /// Matches the station sheet's, and deliberately not smaller: at 0.12 the
  /// tray read as a hairline the user had to discover, rather than a handle
  /// that is obviously there to be pulled.
  static const double peekExtent = 0.14;
  static const double _rest = 0.38;
  static const double _expanded = 1;

  @override
  State<MeshNodeSheet> createState() => _MeshNodeSheetState();
}

class _MeshNodeSheetState extends State<MeshNodeSheet> {
  /// Live sheet fraction — drives the chrome (grip, flush top) only.
  final ValueNotifier<double> _extent = ValueNotifier(MeshNodeSheet.peekExtent);

  int? _seededRevision;
  int? _seededNode;

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.selectionRevision,
      builder: (context, revision, _) => ValueListenableBuilder<int?>(
        valueListenable: widget.selected,
        builder: (context, nodeNum, _) {
          final initial = nodeNum == null
              ? MeshNodeSheet.peekExtent
              : MeshNodeSheet._rest;
          // The key remount is what sets `initialChildSize`; seed the chrome to
          // match, because the sheet only notifies its extent after a drag.
          if (revision != _seededRevision || nodeNum != _seededNode) {
            _seededRevision = revision;
            _seededNode = nodeNum;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _extent.value = initial;
            });
          }
          return ExtentSheetChrome(
            extent: _extent,
            keyValue: nodeNum == null ? 'peek' : 'sel-$revision',
            initial: initial,
            min: MeshNodeSheet.peekExtent,
            max: MeshNodeSheet._expanded,
            snapSizes: const [MeshNodeSheet._rest],
            content: (context, scrollController) => _Body(
              store: widget.store,
              nodeNum: nodeNum,
              scrollController: scrollController,
              extent: _extent,
              routeState: widget.routeState,
              connected: widget.connected,
              traceCooldown: widget.traceCooldown,
              onTraceRoute: widget.onTraceRoute,
              onClose: widget.onClose,
            ),
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.store,
    required this.nodeNum,
    required this.scrollController,
    required this.extent,
    required this.routeState,
    required this.connected,
    required this.traceCooldown,
    required this.onTraceRoute,
    required this.onClose,
  });

  final MeshNodeStore store;
  final int? nodeNum;
  final ScrollController scrollController;
  final ValueNotifier<double> extent;
  final ValueListenable<MeshRouteState> routeState;

  /// Whether the radio is attached. A probe rides that link, so without it the
  /// button is disabled rather than offered and then failed.
  final ValueListenable<bool> connected;

  /// Seconds until the radio will accept another probe; 0 when free.
  final ValueListenable<int> traceCooldown;

  final ValueChanged<int> onTraceRoute;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Rebuilt on the store too, so charge and last-heard keep moving while the
    // sheet is open — a panel frozen at the moment of the tap is wrong within
    // a minute.
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final node = nodeNum == null ? null : store.byNum(nodeNum!);
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.zero,
          children: [
            SheetGrip(extent: extent),
            if (node == null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                child: EmptyView(
                  icon: Icons.hub_outlined,
                  message: l10n.meshtasticTapNode,
                ),
              )
            else
              MeshNodeDetail(
                node: node,
                store: store,
                online: store.isOnline(node),
                routeState: routeState,
                connected: connected,
                traceCooldown: traceCooldown,
                onTraceRoute: onTraceRoute,
                onClose: onClose,
              ),
          ],
        );
      },
    );
  }
}
