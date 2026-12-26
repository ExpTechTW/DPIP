/// The typhoon layer's detail sheet (拖盤): CWA-style bulletin, warning,
/// and tapped forecast detail (latest bulletin; satellite aligned on the map).
///
/// Mechanics match [StationSheet]: drag to full height (`1.0`), flush with the
/// status bar, grip hides at top. The storm name is the hero typography.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_bulletin.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_warning_block.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_waypoint_card.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:material_ui/material_ui.dart';

class TyphoonPanel extends StatefulWidget {
  const TyphoonPanel({super.key, required this.layer});

  final TyphoonMapLayer layer;

  /// Collapsed peek height — also used by the map scaffold when framing.
  static const double peekExtent = 0.22;
  static const double _rest = 0.55;
  static const double _expanded = 1.0;

  @override
  State<TyphoonPanel> createState() => _TyphoonPanelState();
}

class _TyphoonPanelState extends State<TyphoonPanel> {
  final ValueNotifier<double> _extent = ValueNotifier(TyphoonPanel.peekExtent);
  int? _seededRevision;
  String? _seededTap;

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layer = widget.layer;
    return ValueListenableBuilder<int>(
      valueListenable: layer.tapRevision,
      builder: (context, revision, _) => ValueListenableBuilder<String?>(
        valueListenable: layer.tapped,
        builder: (context, tapped, _) {
          final popped = tapped != null;
          final initial = popped ? TyphoonPanel._rest : TyphoonPanel.peekExtent;
          if (revision != _seededRevision || tapped != _seededTap) {
            _seededRevision = revision;
            _seededTap = tapped;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _extent.value = initial;
            });
          }
          return ExtentSheetChrome(
            extent: _extent,
            keyValue: popped ? 'wp-$revision' : 'peek',
            initial: initial,
            min: TyphoonPanel.peekExtent,
            max: TyphoonPanel._expanded,
            snapSizes: const [TyphoonPanel._rest],
            content: (context, scrollController) => ListView(
              controller: scrollController,
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.md,
              ),
              children: [
                SheetGrip(extent: _extent),
                TyphoonBulletin(
                  layer: layer,
                  extent: _extent,
                  peekExtent: TyphoonPanel.peekExtent,
                ),
                TyphoonWarningBlock(layer: layer),
                TyphoonWaypointCard(layer: layer),
              ],
            ),
          );
        },
      ),
    );
  }
}
