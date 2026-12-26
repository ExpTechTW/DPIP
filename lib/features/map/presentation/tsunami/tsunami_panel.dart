/// Bottom sheet for a CWA tsunami bulletin: the report picker, the bulletin
/// text, the source earthquake, and the predicted / observed coastal heights.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/map/presentation/tsunami/panel/tsunami_bulletin_view.dart';
import 'package:dpip/features/map/presentation/tsunami/panel/tsunami_event_picker.dart';
import 'package:dpip/features/map/presentation/tsunami/panel/tsunami_report_picker.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_layer.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:material_ui/material_ui.dart';

/// Collapsible tsunami bulletin sheet — the text half of the layer, on the same
/// peek / rest / full skeleton as the station, DPM and typhoon sheets.
///
/// It renders [TsunamiMapLayer.state] rather than fetching again: the layer
/// already asked for exactly this bulletin to draw, and a second request would
/// let the map and the panel show two different reports.
class TsunamiPanel extends StatefulWidget {
  const TsunamiPanel({super.key, required this.layer});

  final TsunamiMapLayer layer;

  /// Collapsed peek height — also what the scaffold frames around.
  static const double peekExtent = 0.22;
  static const double _rest = 0.58;
  static const double _expanded = 1;

  @override
  State<TsunamiPanel> createState() => _TsunamiPanelState();
}

class _TsunamiPanelState extends State<TsunamiPanel> {
  final ValueNotifier<double> _extent = ValueNotifier(TsunamiPanel.peekExtent);

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExtentSheetChrome(
    extent: _extent,
    keyValue: 'tsunami',
    initial: TsunamiPanel.peekExtent,
    min: TsunamiPanel.peekExtent,
    max: TsunamiPanel._expanded,
    snapSizes: const [TsunamiPanel._rest],
    content: (context, scrollController) => ListView(
      controller: scrollController,
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
      ),
      children: [
        SheetGrip(extent: _extent),
        // The picker sits above the report it picks, so it is reachable at the
        // sheet's resting height — switching 第1報 / 第3報 must not require
        // dragging the sheet open first.
        TsunamiEventPicker(layer: widget.layer),
        TsunamiReportPicker(layer: widget.layer),
        ListenableBuilder(
          listenable: Listenable.merge([
            widget.layer.state,
            widget.layer.events,
            widget.layer.viewingHistory,
          ]),
          builder: (context, _) {
            final l10n = AppLocalizations.of(context);
            final layer = widget.layer;
            final hasHistory = layer.events.value.isNotEmpty;
            return switch (layer.state.value) {
              null => const _Pending(),
              // History with nothing picked, or with no past events at all, is
              // an empty state — never the blank sheet this used to render.
              Ok(value: null) when layer.viewingHistory.value => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: EmptyView(
                  icon: Icons.history,
                  message: l10n.tsunamiHistoryEmpty,
                ),
              ),
              // Nothing current is not an all-clear: either CWA has issued
              // nothing at all, or the newest event aged out of the seven-day
              // window and is still browsable under History.
              Ok(value: null) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: EmptyView(
                  icon: hasHistory ? Icons.history : Icons.check_circle_outline,
                  message: hasHistory
                      ? l10n.tsunamiNoCurrent
                      : l10n.tsunamiEmpty,
                ),
              ),
              Err(:final failure) => ErrorView(
                headline: l10n.commonFetchFailed,
                detail: failure.message,
                onRetry: layer.load,
              ),
              Ok(:final value?) => TsunamiBulletinView(report: value),
            };
          },
        ),
      ],
    ),
  );
}

/// The fetch is still in flight.
class _Pending extends StatelessWidget {
  const _Pending();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
    child: LoadingView(),
  );
}
