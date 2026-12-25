/// The spectrogram layer's sheet: the last five minutes of one station, as a
/// waveform above its spectrogram, and where to go for more.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/map/presentation/waveform_colors.dart';
import 'package:dpip/features/map/presentation/waveform_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:dpip/shared/navigation/run_while_on_screen.dart';
import 'package:dpip/shared/widgets/empty_view.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:dpip/shared/widgets/freshness_banner.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:dpip/shared/widgets/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seedlink/widgets.dart';

/// Low enough that a usual phone shows both plots with the sheet at rest, above
/// the navigation bar that covers its lower end.
const _traceHeight = 96.0;
const _spectrogramHeight = 140.0;

final DateFormat _clock = DateFormat('HH:mm');

String _formatTime(DateTime time) => _clock.format(AppTime.taipei(time));

/// The plots only label round numbers, so this is all of their digits: a quiet
/// site reads in hundredths of a µm/s and a strong shake in ten thousands.
final NumberFormat _number = NumberFormat('0.######', 'en');

String _formatFrequency(double hertz) => '${_number.format(hertz)} Hz';

String _formatVelocity(double velocity) => '±${_number.format(velocity)} µm/s';

/// ExpTech's desktop waveform analyser: what it is, and its downloads.
const _quakeNekoUrl = 'https://exptech.dev/quakeneko/';

/// Loads the stations when it appears, and has [waveforms] connected only while
/// it is on screen.
class WaveformSheet extends StatefulWidget {
  const WaveformSheet({super.key, required this.waveforms, required this.taps});

  final WaveformController waveforms;

  /// Counts the taps on a station; each brings a lowered sheet back up.
  final ValueListenable<int> taps;

  /// How much of the map's height the sheet covers as it opens.
  static const double restExtent = 0.58;

  /// The least it can be lowered to: as low as the other station sheets.
  static const double _peekExtent = 0.14;

  @override
  State<WaveformSheet> createState() => _WaveformSheetState();
}

class _WaveformSheetState extends State<WaveformSheet>
    with WidgetsBindingObserver, RunWhileOnScreen {
  final ValueNotifier<double> _extent = ValueNotifier(WaveformSheet.restExtent);

  @override
  int get tabIndex => MapPage.tabIndex;

  @override
  void initState() {
    super.initState();
    unawaited(widget.waveforms.loadStations());
  }

  @override
  void startRunning() => widget.waveforms.start();

  @override
  void stopRunning() => widget.waveforms.stop();

  @override
  void dispose() {
    widget.waveforms.stop();
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: widget.taps,
    builder: (_, taps, _) => ExtentSheetChrome(
      extent: _extent,
      keyValue: taps,
      initial: WaveformSheet.restExtent,
      min: WaveformSheet._peekExtent,
      max: 1,
      snapSizes: const [WaveformSheet.restExtent],
      content: (context, scrollController) => ListenableBuilder(
        listenable: widget.waveforms,
        builder: (context, _) => ListView(
          controller: scrollController,
          padding: EdgeInsets.only(
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SheetGrip(extent: _extent),
            if (widget.waveforms.station == null)
              _NoStation(widget.waveforms)
            else
              _Station(widget.waveforms),
          ],
        ),
      ),
    ),
  );
}

/// What the sheet says before there is a station to show.
class _NoStation extends StatelessWidget {
  const _NoStation(this.waveforms);

  final WaveformController waveforms;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (waveforms.stations) {
      null => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: LoadingView(),
      ),
      Err() => ErrorView(
        headline: l10n.commonFetchFailed,
        onRetry: waveforms.loadStations,
      ),
      Ok() => Column(
        children: [
          EmptyView(
            icon: Icons.sensors_off_outlined,
            message: l10n.waveformNoStations,
          ),
          FilledButton.tonalIcon(
            onPressed: waveforms.loadStations,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.commonRetry),
          ),
        ],
      ),
    };
  }
}

/// The station shown and its plots.
class _Station extends StatelessWidget {
  const _Station(this.waveforms);

  final WaveformController waveforms;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final station = waveforms.station!;
    final name = waveforms.nameOf(l10n, station);
    final status = waveforms.status;
    // Nothing on screen is out of date then: there is nothing on it.
    final silent = status == RealtimeStatus.stale && waveforms.trace.isEmpty;
    final style = SeismicPlotStyle(
      surface: colors.surfaceContainer,
      trace: WaveformColors.trace(colors.brightness),
      grid: colors.outlineVariant,
      label: theme.textTheme.labelSmall!.copyWith(
        color: colors.onSurfaceVariant,
      ),
      ramp: WaveformColors.ramp,
    );
    const levels = WaveformColors.levels;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  Text(name, style: theme.textTheme.titleMedium),
                  _Freshness(waveforms),
                ],
              ),
              Text(
                l10n.waveformOperator(station.id.network),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (!silent &&
            (status == RealtimeStatus.stale ||
                status == RealtimeStatus.offline))
          FreshnessBanner.feed(status: status),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              if (silent)
                EmptyView(
                  icon: Icons.sensors_off_outlined,
                  message: l10n.waveformNoData,
                )
              else
                Material(
                  color: colors.surfaceContainer,
                  borderRadius: AppRadius.large,
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.xs,
                      children: [
                        _Plot(
                          title: l10n.waveformTrace,
                          detail: Text(
                            l10n.waveformBand,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          height: _traceHeight,
                          semanticsLabel: l10n.waveformPlotSemanticsLabel(
                            l10n.waveformTrace,
                            name,
                          ),
                          plot: WaveformView(
                            trace: waveforms.trace,
                            span: WaveformController.span,
                            now: waveforms.tickedAt,
                            repaint: waveforms.ticks,
                            style: style,
                            formatTime: _formatTime,
                            formatAmplitude: _formatVelocity,
                          ),
                        ),
                        _Plot(
                          title: l10n.waveformSpectrogram,
                          detail: _RampKey(style.ramp),
                          height: _spectrogramHeight,
                          semanticsLabel: l10n.waveformPlotSemanticsLabel(
                            l10n.waveformSpectrogram,
                            name,
                          ),
                          plot: SpectrogramView(
                            spectrogram: waveforms.spectrogram,
                            span: WaveformController.span,
                            now: waveforms.tickedAt,
                            repaint: waveforms.ticks,
                            style: style,
                            low: levels.low,
                            high: levels.high,
                            band: WaveformController.band,
                            formatTime: _formatTime,
                            formatFrequency: _formatFrequency,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const _QuakeNekoCard(),
              Text(
                l10n.waveformDisclaimer,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Leads whoever wants more than one filtered channel to the desktop app.
class _QuakeNekoCard extends StatelessWidget {
  const _QuakeNekoCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.large,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.desktop_windows_outlined),
        title: Text(l10n.waveformMore),
        subtitle: Text(l10n.waveformMoreSubtitle),
        trailing: const Icon(Icons.open_in_new),
        onTap: () => openExternalLink(context, _quakeNekoUrl),
      ),
    );
  }
}

/// How current the trace is, in words. It follows [WaveformController.ticks]
/// by itself, so a new sample's time does not rebuild the sheet.
class _Freshness extends StatelessWidget {
  const _Freshness(this.controller);

  final WaveformController controller;

  /// From here on a reader comparing the plots with what they feel is misled
  /// unless told.
  static const _worthSaying = Duration(seconds: 10);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: controller.ticks,
      builder: (_, _) {
        final newest = controller.trace.newest;
        final behind = newest == null
            ? Duration.zero
            : controller.tickedAt().difference(newest);
        final text = switch (controller.status) {
          RealtimeStatus.connecting => l10n.feedConnecting,
          RealtimeStatus.live when behind >= _worthSaying =>
            l10n.waveformBehind(behind.inSeconds),
          _ when newest != null => l10n.waveformNewest(_formatTime(newest)),
          _ => '',
        };
        return Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        );
      },
    );
  }
}

class _Plot extends StatelessWidget {
  const _Plot({
    required this.title,
    required this.detail,
    required this.height,
    required this.semanticsLabel,
    required this.plot,
  });

  final String title;

  /// Beside the title, or under it where that is too narrow: how to read the
  /// plot.
  final Widget detail;
  final double height;

  /// What the plot shows, for whoever cannot see it.
  final String semanticsLabel;
  final Widget plot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              Text(title, style: theme.textTheme.labelMedium),
              detail,
            ],
          ),
        ),
        SizedBox(
          height: height,
          child: Semantics(
            label: semanticsLabel,
            container: true,
            image: true,
            child: plot,
          ),
        ),
      ],
    );
  }
}

/// Which end of the spectrogram's colours is the strong one.
class _RampKey extends StatelessWidget {
  const _RampKey(this.ramp);

  final List<Color> ramp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        Flexible(child: Text(l10n.waveformQuiet, style: style)),
        Flexible(
          child: Container(
            width: 96,
            height: AppSpacing.sm,
            decoration: BoxDecoration(
              borderRadius: AppRadius.small,
              gradient: LinearGradient(colors: ramp),
            ),
          ),
        ),
        Flexible(child: Text(l10n.waveformStrong, style: style)),
      ],
    );
  }
}
