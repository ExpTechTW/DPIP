/// The spectrogram layer's sheet: the last five minutes of one station, as a
/// spectrogram or a waveform. It is no higher than the one plot needs, so the
/// stations stay in view.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/features/map/presentation/pages/map_page.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_colors.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:dpip/shared/navigation/run_while_on_screen.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/freshness_banner.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seedlink/widgets.dart';

const _plotHeight = 110.0;

/// What the rest of the sheet takes above the navigation bar, and how much of
/// that grows with the text.
const _fixedHeight = 84.0;
const _textHeight = 70.0;
const _loweredFixedHeight = 34.0;
const _loweredTextHeight = 20.0;

final DateFormat _clock = DateFormat('HH:mm');

String _formatTime(DateTime time) => _clock.format(AppTime.taipei(time));

/// The plots only label round numbers, so this is all of their digits: a quiet
/// site reads in hundredths of a µm/s and a strong shake in ten thousands.
final NumberFormat _number = NumberFormat('0.######', 'en');

String _formatFrequency(double hertz) => '${_number.format(hertz)} Hz';

String _formatVelocity(double velocity) => '±${_number.format(velocity)} µm/s';

/// ExpTech's desktop waveform analyser: what it is, and its downloads.
const _quakeNekoUrl = 'https://exptech.dev/quakeneko/';

enum _Plot { spectrogram, waveform }

/// Loads the stations when it appears, and has [waveforms] connected only while
/// it is on screen, lowered or not: the dots live off it too.
class WaveformSheet extends StatefulWidget {
  const WaveformSheet({super.key, required this.waveforms, required this.taps});

  final WaveformController waveforms;

  /// Counts the taps on a station; each brings a lowered sheet back up.
  final ValueListenable<int> taps;

  /// About what the sheet covers at rest on a usual phone, for framing the map.
  /// The sheet itself goes by the height of what is on it.
  static const double usualExtent = 0.42;

  @override
  State<WaveformSheet> createState() => _WaveformSheetState();
}

class _WaveformSheetState extends State<WaveformSheet>
    with WidgetsBindingObserver, RunWhileOnScreen {
  final _sheet = DraggableScrollableController();
  final _extent = ValueNotifier(WaveformSheet.usualExtent);

  /// The two heights of the sheet, as shares of the map's: all of one plot, or
  /// only the line with the station's name.
  var _rest = WaveformSheet.usualExtent;
  var _lowered = WaveformSheet.usualExtent;

  var _plot = _Plot.spectrogram;

  @override
  int get tabIndex => MapPage.tabIndex;

  @override
  void initState() {
    super.initState();
    widget.taps.addListener(_raise);
    unawaited(widget.waveforms.loadStations());
  }

  @override
  void didUpdateWidget(WaveformSheet old) {
    super.didUpdateWidget(old);
    old.taps.removeListener(_raise);
    widget.taps.addListener(_raise);
  }

  @override
  void startRunning() => widget.waveforms.start();

  @override
  void stopRunning() => widget.waveforms.stop();

  @override
  void dispose() {
    widget.taps.removeListener(_raise);
    widget.waveforms.stop();
    _sheet.dispose();
    _extent.dispose();
    super.dispose();
  }

  void _raise() {
    if (!_sheet.isAttached || _sheet.size >= _rest) return;
    unawaited(
      _sheet.animateTo(
        _rest,
        duration: AppMotion.medium,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _measure(BuildContext context, double height) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final text = MediaQuery.textScalerOf(context).scale(1);
    double share(double fixed, double scaled) =>
        clampDouble((fixed + scaled * text + inset) / height, 0, 0.6);
    _rest = share(_plotHeight + _fixedHeight, _textHeight);
    _lowered = share(_loweredFixedHeight, _loweredTextHeight);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _measure(context, constraints.maxHeight);
      return ExtentSheetChrome(
        extent: _extent,
        controller: _sheet,
        keyValue: null,
        initial: _rest,
        min: _lowered,
        max: _rest,
        snapSizes: [_rest],
        content: (context, scrollController) => ListenableBuilder(
          listenable: widget.waveforms,
          builder: (context, _) => ListView(
            controller: scrollController,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              SheetGrip(extent: _extent),
              if (widget.waveforms.station == null)
                _NoStation(widget.waveforms)
              else
                _Station(
                  widget.waveforms,
                  plot: _plot,
                  onPlot: (plot) => setState(() => _plot = plot),
                ),
            ],
          ),
        ),
      );
    },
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
      null => const LoadingView(),
      Err() => ErrorView(
        headline: l10n.commonFetchFailed,
        onRetry: waveforms.loadStations,
      ),
      Ok() => Column(
        mainAxisSize: MainAxisSize.min,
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

/// The station shown and one of its plots.
class _Station extends StatelessWidget {
  const _Station(this.waveforms, {required this.plot, required this.onPlot});

  final WaveformController waveforms;
  final _Plot plot;
  final ValueChanged<_Plot> onPlot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final station = waveforms.station!;
    final name = waveforms.nameOf(l10n, station);
    final status = waveforms.status;
    // Nothing on screen is out of date then: there is nothing on it.
    final silent = status == RealtimeStatus.stale && waveforms.trace.isEmpty;
    final small = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        _Ends(
          Text(name, style: theme.textTheme.titleMedium),
          SegmentedButton<_Plot>(
            segments: [
              ButtonSegment(
                value: _Plot.spectrogram,
                label: Text(l10n.waveformSpectrogram),
              ),
              ButtonSegment(
                value: _Plot.waveform,
                label: Text(l10n.waveformTrace),
              ),
            ],
            selected: {plot},
            onSelectionChanged: (selection) => onPlot(selection.first),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        _Ends(
          Text(l10n.waveformOperator(station.id.network), style: small),
          _Freshness(waveforms, style: small),
        ),
        if (!silent &&
            (status == RealtimeStatus.stale ||
                status == RealtimeStatus.offline))
          ClipRRect(
            borderRadius: AppRadius.small,
            child: FreshnessBanner.feed(status: status),
          ),
        if (silent)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _plotHeight),
            child: EmptyView(
              icon: Icons.sensors_off_outlined,
              message: l10n.waveformNoData,
            ),
          )
        else
          Material(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: AppRadius.small,
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: _plotHeight,
              child: Semantics(
                label: l10n.waveformPlotSemanticsLabel(switch (plot) {
                  _Plot.spectrogram => l10n.waveformSpectrogram,
                  _Plot.waveform => l10n.waveformTrace,
                }, name),
                container: true,
                image: true,
                child: _plotView(theme),
              ),
            ),
          ),
        _Ends(
          // As large for either plot, so nothing moves between them.
          IndexedStack(
            index: plot.index,
            alignment: AlignmentDirectional.centerStart,
            children: [
              for (final plot in _Plot.values)
                switch (plot) {
                  _Plot.spectrogram => _RampKey(
                    WaveformColors.ramp,
                    style: small,
                  ),
                  _Plot.waveform => Text(l10n.waveformBand, style: small),
                },
            ],
          ),
          TextButton.icon(
            onPressed: () => openExternalLink(context, _quakeNekoUrl),
            icon: const Icon(Icons.open_in_new, size: 14),
            iconAlignment: IconAlignment.end,
            label: Text(l10n.waveformMore),
            style: TextButton.styleFrom(
              textStyle: theme.textTheme.labelSmall,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              minimumSize: const Size(0, 40),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        Text(l10n.waveformDisclaimer, style: small),
      ],
    );
  }

  Widget _plotView(ThemeData theme) {
    final colors = theme.colorScheme;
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
    return switch (plot) {
      _Plot.spectrogram => SpectrogramView(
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
      _Plot.waveform => WaveformView(
        trace: waveforms.trace,
        span: WaveformController.span,
        now: waveforms.tickedAt,
        repaint: waveforms.ticks,
        style: style,
        formatTime: _formatTime,
        formatAmplitude: _formatVelocity,
      ),
    };
  }
}

/// Two things at the ends of a line, or under each other where it is too short.
class _Ends extends StatelessWidget {
  const _Ends(this.start, this.end);

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.sm,
    children: [start, end],
  );
}

/// How current the trace is, in words. It follows [WaveformController.ticks]
/// by itself, so a new sample's time does not rebuild the sheet.
class _Freshness extends StatelessWidget {
  const _Freshness(this.controller, {required this.style});

  final WaveformController controller;
  final TextStyle? style;

  /// From here on a reader comparing the plots with what they feel is misled
  /// unless told.
  static const _worthSaying = Duration(seconds: 10);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
        return Text(text, style: style);
      },
    );
  }
}

/// Which end of the spectrogram's colours is the strong one.
class _RampKey extends StatelessWidget {
  const _RampKey(this.ramp, {required this.style});

  final List<Color> ramp;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        Flexible(child: Text(l10n.waveformQuiet, style: style)),
        Flexible(
          child: Container(
            width: 72,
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
