/// A sheet's list that comes back where it was last scrolled to.
library;

import 'package:material_ui/material_ui.dart';

/// Last scroll offset per [RememberedOffsetList.storageKey], kept for the
/// app's lifetime.
///
/// Not [PageStorage]: every [showModalBottomSheet] call pushes a fresh
/// [ModalRoute], and `ModalRoute` gives its content its own private
/// [PageStorageBucket] (see `_ModalScopeState.build` in the framework's
/// `routes.dart`) — thrown away the moment the route pops. A `PageStorageKey`
/// on the list, as an earlier version of this used, only ever wrote to that
/// bucket-of-the-moment and had nothing to read back from on the next open.
/// This map outlives the route instead.
final Map<String, double> _rememberedListOffset = {};

/// A [ListView] that restores its scroll offset from
/// [_rememberedListOffset] on first layout and keeps that entry updated as
/// the user scrolls — see [_rememberedListOffset] for why [PageStorage]
/// cannot do this for a widget that lives inside a modal bottom sheet.
class RememberedOffsetList extends StatefulWidget {
  const RememberedOffsetList({
    super.key,
    required this.storageKey,
    required this.scrollController,
    required this.sheetController,
    required this.expandedSize,
    required this.padding,
    required this.children,
  });

  final String storageKey;
  final ScrollController scrollController;

  /// Resizes the *sheet* itself, separately from [scrollController]'s own
  /// scroll offset — see [_RememberedOffsetListState.initState] for why
  /// restoring a remembered offset needs this too.
  final DraggableScrollableController sheetController;

  /// The sheet's size at full height, as a fraction of its parent.
  final double expandedSize;
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  State<RememberedOffsetList> createState() => _RememberedOffsetListState();
}

class _RememberedOffsetListState extends State<RememberedOffsetList> {
  @override
  void initState() {
    super.initState();
    final offset = _rememberedListOffset[widget.storageKey];
    if (offset == null || offset <= 0) return;
    // The controller isn't attached to a position until the sheet's first
    // frame lays out the list beneath it — jumping any earlier throws.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A nonzero list offset can only have been recorded while the sheet
      // was already at its max height — `DraggableScrollableSheet` routes a
      // drag into resizing the sheet, not scrolling the list, for as long as
      // the list's own `pixels` is 0 (see the framework's
      // `_DraggableScrollableSheetScrollPosition.listShouldScroll`).
      // Restoring the list's `pixels` without first restoring that height
      // left the sheet's own size at its small initial value while `pixels`
      // read nonzero — which flips `listShouldScroll` permanently true, so
      // every drag afterwards scrolled the list instead of resizing the
      // sheet, and the sheet could never reach full height again.
      widget.sheetController.jumpTo(widget.expandedSize);
      // `jumpTo` resizes the sheet by notifying a listener the surrounding
      // `ValueListenableBuilder` rebuilds from — that rebuild, and the
      // relayout of this list to the taller viewport it produces, only lands
      // on the *next* frame, so the scroll offset restore needs one frame of
      // its own after this to read a `maxScrollExtent` that already accounts
      // for the full-height list.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.scrollController.hasClients) return;
        final max = widget.scrollController.position.maxScrollExtent;
        widget.scrollController.jumpTo(offset.clamp(0.0, max));
      });
    });
  }

  bool _onScroll(ScrollNotification notification) {
    _rememberedListOffset[widget.storageKey] = notification.metrics.pixels;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ListView(
        controller: widget.scrollController,
        padding: widget.padding,
        children: widget.children,
      ),
    );
  }
}
