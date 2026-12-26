/// The collapsible detail sheet for a station-value map layer: the tapped
/// station's current reading and its 24h / 7d trend chart.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_sheet_hero.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_sheet_source.dart';
import 'package:dpip/features/map/presentation/stations/sheet/station_trend_chart.dart';
import 'package:dpip/features/map/presentation/stations/sheet/trend_range_toggle.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

export 'package:dpip/features/map/presentation/stations/sheet/station_sheet_source.dart';

/// A draggable bottom sheet for a station-value layer.
///
/// Mechanics match [TyphoonPanel]: bottom-aligned, `expand: false` (map above
/// stays tappable), and a key remount to pop/collapse. Trend futures are cached
/// on this State so a remount does not re-hit the network or flash the chart.
///
/// At full height the sheet merges with the status-bar band: the grip hides,
/// top corners flush, and content clears the safe inset while the sheet colour
/// fills behind the system UI — one continuous panel, not a floating card.
class StationSheet extends StatefulWidget {
  const StationSheet({super.key, required this.source});

  final StationSheetSource source;

  /// Collapsed peek height — also used by the map scaffold when framing.
  static const double peekExtent = 0.14;
  static const double _rest = 0.42;
  static const double _expanded = 1.0;

  @override
  State<StationSheet> createState() => _StationSheetState();
}

class _StationSheetState extends State<StationSheet> {
  /// `stationId|range` → in-flight / completed trend fetch.
  final Map<String, Future<Result<TrendSeries>>> _trendCache = {};

  /// Live sheet fraction — chrome (grip / flush / status-bar fill) only.
  final ValueNotifier<double> _extent = ValueNotifier(StationSheet.peekExtent);

  /// Last selection we seeded [_extent] for — don't clobber a mid-drag extent
  /// on unrelated rebuilds.
  int? _seededRevision;
  String? _seededStationId;

  Future<Result<TrendSeries>> _trend(String id, String range) {
    final key = '$id|$range';
    return _trendCache.putIfAbsent(key, () => widget.source.trend(id, range));
  }

  void _invalidateTrend(String id, String range) {
    _trendCache.remove('$id|$range');
  }

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    return ValueListenableBuilder<int>(
      valueListenable: source.selectionRevision,
      builder: (context, revision, _) => ValueListenableBuilder<String?>(
        valueListenable: source.selection,
        builder: (context, stationId, _) {
          final selected = stationId != null;
          final initial = selected
              ? StationSheet._rest
              : StationSheet.peekExtent;
          // Key remount sets initialChildSize (typhoon pattern). Seed chrome
          // to match — DSS only notifies after the first drag.
          if (revision != _seededRevision || stationId != _seededStationId) {
            _seededRevision = revision;
            _seededStationId = stationId;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _extent.value = initial;
            });
          }
          return ExtentSheetChrome(
            extent: _extent,
            keyValue: selected ? 'sel-$revision' : 'peek',
            initial: initial,
            min: StationSheet.peekExtent,
            max: StationSheet._expanded,
            snapSizes: const [StationSheet._rest],
            content: (context, scrollController) => stationId == null
                ? _EmptyBody(
                    scrollController: scrollController,
                    extent: _extent,
                  )
                : _SheetBody(
                    source: source,
                    stationId: stationId,
                    scrollController: scrollController,
                    loadTrend: _trend,
                    invalidateTrend: _invalidateTrend,
                    extent: _extent,
                  ),
          );
        },
      ),
    );
  }
}

/// Peek: grab handle + "tap a station" hint.
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.scrollController, required this.extent});

  final ScrollController scrollController;
  final ValueListenable<double> extent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      controller: scrollController,
      // Scrollables inherit MediaQuery padding by default — that would shove a
      // status-bar-sized gap above the grip even with no SafeArea wrapper.
      padding: EdgeInsets.zero,
      children: [
        SheetGrip(extent: extent),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Row(
            children: [
              Icon(Icons.touch_app_outlined, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  l10n.stationSheetEmpty,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetBody extends StatefulWidget {
  const _SheetBody({
    required this.source,
    required this.stationId,
    required this.scrollController,
    required this.loadTrend,
    required this.invalidateTrend,
    required this.extent,
  });

  final StationSheetSource source;
  final String stationId;
  final ScrollController scrollController;
  final Future<Result<TrendSeries>> Function(String id, String range) loadTrend;
  final void Function(String id, String range) invalidateTrend;
  final ValueListenable<double> extent;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  String _range = '24h';
  int _attempt = 0;
  late Future<Result<TrendSeries>> _future = widget.loadTrend(
    widget.stationId,
    _range,
  );

  @override
  void didUpdateWidget(_SheetBody old) {
    super.didUpdateWidget(old);
    if (old.stationId != widget.stationId) _useCached();
  }

  void _useCached() => setState(() {
    _attempt++;
    _future = widget.loadTrend(widget.stationId, _range);
  });

  void _refetch() {
    widget.invalidateTrend(widget.stationId, _range);
    _useCached();
  }

  void _setRange(String range) {
    if (range == _range) return;
    setState(() {
      _range = range;
      _attempt++;
      _future = widget.loadTrend(widget.stationId, _range);
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.stationId;
    final reading = widget.source.reading(id);
    // ListView (not SliverFillRemaining): FillRemaining + AnimatedSize under a
    // resizing DSS marks parentData dirty mid-semantics flush and asserts in
    // debug. Chart height lerps with extent instead.
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.zero,
      children: [
        SheetGrip(extent: widget.extent),
        StationSheetHero(
          extent: widget.extent,
          name: widget.source.stationName(id),
          subtitle: widget.source.stationSubtitle(id),
          reading: reading,
          readingIcon: widget.source.readingIcon(id),
          valueColor: widget.source.valueColor(id),
          onClose: widget.source.close,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: TrendRangeToggle(range: _range, onChanged: _setRange),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: _ChartCard(
            child: _ExtentChartSlot(
              extent: widget.extent,
              child: FutureBuilder<Result<TrendSeries>>(
                key: ValueKey('${id}_$_range$_attempt'),
                future: _future,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LoadingView();
                  return snapshot.data!.when(
                    ok: (series) => StationTrendChart(
                      series: series,
                      range: _range,
                      unit: widget.source.unit,
                      accent: widget.source.valueColor(id),
                      fixedMinY: widget.source.chartMinY,
                      fixedMaxY: widget.source.chartMaxY,
                      bars: widget.source.chartBars,
                    ),
                    err: (failure) =>
                        ErrorView(detail: failure.message, onRetry: _refetch),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sizes the trend plot from sheet [extent] — compact at rest, tall when full
/// — without SliverFillRemaining (unsafe under DSS resize).
class _ExtentChartSlot extends StatelessWidget {
  const _ExtentChartSlot({required this.extent, required this.child});

  final ValueListenable<double> extent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return ValueListenableBuilder<double>(
      valueListenable: extent,
      child: child,
      builder: (context, e, child) {
        final t =
            ((e - StationSheet._rest) /
                    (StationSheet._expanded - StationSheet._rest))
                .clamp(0.0, 1.0);
        // Grow with the sheet, but leave room below — never fill leftover void.
        final compact = (screenH * 0.28).clamp(220.0, 300.0);
        final expanded = (screenH * 0.42).clamp(300.0, 420.0);
        final height = compact + (expanded - compact) * t;
        return SizedBox(height: height, child: child);
      },
    );
  }
}

/// Soft inset panel that frames the trend plot so the curve reads as a card
/// content block rather than floating on the sheet.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadius.medium,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: child,
      ),
    );
  }
}
