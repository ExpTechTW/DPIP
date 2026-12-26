/// Live phone seismometer.
///
/// Sampling runs while this page is on screen, as [RunWhileOnScreen] defines
/// it. The state disposes the controller.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/seismometer/presentation/pages/seismometer_page/seismometer_reading_card.dart';
import 'package:dpip/features/seismometer/presentation/pages/seismometer_page/seismometer_stats_row.dart';
import 'package:dpip/features/seismometer/presentation/pages/seismometer_page/seismometer_waveform_card.dart';
import 'package:dpip/features/seismometer/presentation/seismometer_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/run_while_on_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Phone seismometer: instrumental intensity, a three-axis trace, and the
/// session peaks.
class SeismometerPage extends StatefulWidget {
  const SeismometerPage({
    super.key,
    required this.tabIndex,
    this.createController,
  });

  /// Called once from [State.initState]. Null uses [SeismometerController.new].
  @visibleForTesting
  final SeismometerController Function()? createController;

  /// The shell branch this page lives in. The measurement stops while that
  /// branch is not the one on screen.
  final int tabIndex;

  @override
  State<SeismometerPage> createState() => _SeismometerPageState();
}

class _SeismometerPageState extends State<SeismometerPage>
    with WidgetsBindingObserver, RunWhileOnScreen {
  late final SeismometerController _controller;

  @override
  int get tabIndex => widget.tabIndex;

  @override
  void initState() {
    super.initState();
    _controller = (widget.createController ?? SeismometerController.new)();
  }

  @override
  void startRunning() => _controller.start();

  @override
  void stopRunning() => _controller.stop();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.seismometerTitle),
        actions: [
          IconButton(
            tooltip: l10n.seismometerReset,
            onPressed: _controller.resetSession,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      // The trace widget is built with the readings so a stop, which
      // empties the buffer without bumping [waveformRevision], replaces
      // the painter. Batches themselves only repaint.
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              SeismometerReadingCard(controller: _controller),
              const SizedBox(height: AppSpacing.md),
              SeismometerWaveformCard(controller: _controller),
              const SizedBox(height: AppSpacing.md),
              SeismometerStatsRow(controller: _controller),
              const SizedBox(height: AppSpacing.lg),
              _Footnote(l10n.seismometerDisclaimer),
              const SizedBox(height: AppSpacing.sm),
              _Footnote(l10n.seismometerAlgorithm),
            ],
          );
        },
      ),
    );
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
