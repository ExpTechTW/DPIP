/// Bottom sheet to edit a [ReportListQuery] for the earthquake report list.
///
/// Top chrome matches map 拖盤 ([StationSheet] / [TyphoonPanel]): mid-height has
/// a rounded top + grip and no status-bar gap; flush at `1.0` drops radius,
/// hides the grip, and pads content under the status bar.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/domain/report/report_list_query.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_filter/intensity_scale_info_dialog.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_filter/report_filter_card.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_filter/report_filter_dates.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_filter/report_filter_sections.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:dpip/shared/widgets/sheet/sheet_surface.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Result of closing the filter sheet. [query] is always the latest edits so
/// draft survives a dismiss; [search] is true only when the user tapped 查詢.
final class ReportFilterSheetResult {
  const ReportFilterSheetResult({required this.query, required this.search});

  final ReportListQuery query;
  final bool search;
}

/// Opens the filter sheet. Edits are always returned (dismiss or search) so the
/// list page can keep [ReportListQuery] draft until it is popped. Only
/// [ReportFilterSheetResult.search] should trigger a network fetch.
Future<ReportFilterSheetResult?> showReportFilterSheet(
  BuildContext context, {
  required ReportListQuery initial,
}) {
  // Scaffold zeros MediaQuery padding/viewPadding under the AppBar; the modal
  // route does too. Read the FlutterView directly so status-bar inset is real
  // (map 拖盤 never hit this — they sit outside a modal + use page MediaQuery
  // that still has top padding via the shell).
  final systemPadding = MediaQueryData.fromView(View.of(context)).padding;
  return showModalBottomSheet<ReportFilterSheetResult>(
    context: context,
    // Root navigator — shell uses extendBody, so a branch-sheet sits *under*
    // the bottom nav and the action button vanishes behind it.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (context) =>
        _ReportFilterSheet(initial: initial, systemPadding: systemPadding),
  );
}

const double _restExtent = 0.72;
const double _minExtent = 0.45;
const double _maxExtent = 1.0;

const double _magMin = 0;
const double _magMax = 8;
const double _depthFloor = 0;
const double _depthCeil = 150; // top of slider = no max-depth filter
const double _intensityMin = 1;
const double _intensityMax = 9;

class _ReportFilterSheet extends StatefulWidget {
  const _ReportFilterSheet({
    required this.initial,
    required this.systemPadding,
  });

  final ReportListQuery initial;

  /// Raw system insets from the page that opened the sheet (not the modal).
  final EdgeInsets systemPadding;

  @override
  State<_ReportFilterSheet> createState() => _ReportFilterSheetState();
}

class _ReportFilterSheetState extends State<_ReportFilterSheet> {
  final ValueNotifier<double> _extent = ValueNotifier(_restExtent);

  late RangeValues _intensity = RangeValues(
    (widget.initial.minIntensity ?? _intensityMin.toInt())
        .clamp(_intensityMin.toInt(), _intensityMax.toInt())
        .toDouble(),
    (widget.initial.maxIntensity ?? _intensityMax.toInt())
        .clamp(_intensityMin.toInt(), _intensityMax.toInt())
        .toDouble(),
  );
  late RangeValues _magnitude = RangeValues(
    widget.initial.minMagnitude ?? _magMin,
    widget.initial.maxMagnitude ?? _magMax,
  );
  late RangeValues _depth = RangeValues(
    widget.initial.minDepth ?? _depthFloor,
    () {
      final d = widget.initial.maxDepth;
      if (d == null || d >= _depthCeil) return _depthCeil;
      return d.clamp(_depthFloor, _depthCeil);
    }(),
  );
  late DateTimeRange? _dates = reportFilterDatesOf(widget.initial);
  late String _sort = widget.initial.sort ?? _sortDefault;
  late String _order = widget.initial.order ?? _orderDefault;

  static const String _sortDefault = 'time';
  static const String _orderDefault = 'desc';

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  bool get _intensityFull =>
      _intensity.start <= _intensityMin && _intensity.end >= _intensityMax;
  bool get _magnitudeFull =>
      _magnitude.start <= _magMin && _magnitude.end >= _magMax;
  bool get _depthFull =>
      _depth.start <= _depthFloor && _depth.end >= _depthCeil;

  ReportListQuery _build() {
    final dates = _dates;
    return ReportListQuery(
      minIntensity: _intensityFull ? null : _intensity.start.round(),
      maxIntensity: _intensityFull ? null : _intensity.end.round(),
      minMagnitude: _magnitudeFull ? null : _magnitude.start,
      maxMagnitude: _magnitudeFull ? null : _magnitude.end,
      minDepth: _depthFull || _depth.start <= _depthFloor ? null : _depth.start,
      maxDepth: _depthFull || _depth.end >= _depthCeil ? null : _depth.end,
      startTime: dates == null ? null : reportFilterYmd(dates.start),
      endTime: dates == null ? null : reportFilterYmd(dates.end),
      // Omit server defaults so draft.isEmpty / ETag canonical URL stay clean.
      sort: _sort == _sortDefault ? null : _sort,
      order: _order == _orderDefault ? null : _order,
    );
  }

  void _reset() {
    HapticFeedback.selectionClick();
    setState(() {
      _intensity = const RangeValues(_intensityMin, _intensityMax);
      _magnitude = const RangeValues(_magMin, _magMax);
      _depth = const RangeValues(_depthFloor, _depthCeil);
      _dates = null;
      _sort = _sortDefault;
      _order = _orderDefault;
    });
  }

  Future<void> _pickDates() async {
    final today = reportFilterToday;
    final picked = await showDateRangePicker(
      context: context,
      locale: Localizations.localeOf(context),
      firstDate: earliestReportDate,
      lastDate: today,
      initialDateRange: initialReportFilterDates(_dates, today: today),
      helpText: AppLocalizations.of(context).reportFilterDate,
    );
    if (picked == null || !mounted) return;
    setState(() => _dates = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateFmt = DateFormat('yyyy/MM/dd');
    final height = MediaQuery.sizeOf(context).height;

    return SizedBox(
      height: height,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          // Barrier / drag / back — keep edits in draft, don't search.
          Navigator.pop(
            context,
            ReportFilterSheetResult(query: _build(), search: false),
          );
        },
        child: SheetExtentListener(
          extent: _extent,
          child: DraggableScrollableSheet(
            expand: true,
            initialChildSize: _restExtent,
            minChildSize: _minExtent,
            maxChildSize: _maxExtent,
            snap: true,
            snapSizes: const [_restExtent],
            builder: (context, scrollController) {
              // Built once — this outer `builder` only runs once, the same way
              // `DraggableScrollableSheet` itself hands its child down via `child`
              // rather than rebuilding it (see its source). Only `atTop` below
              // needs the live extent; handing the form down via the
              // `ValueListenableBuilder`'s `child` keeps it (three `RangeSlider`s,
              // chips, the date section) out of the per-frame rebuild that used to
              // make dragging this sheet janky.
              final content = Column(
                children: [
                  SheetGrip(extent: _extent),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      // Scrollables inherit MediaQuery padding by
                      // default — that would shove a status-bar gap
                      // above the grip even mid-height.
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: l10n.reportFilterIntensityInfoTitle,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => showIntensityScaleInfo(context),
                              icon: Icon(
                                Icons.info_outline,
                                color: colors.primary,
                              ),
                            ),
                            Icon(Icons.tune, color: colors.primary),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                l10n.reportFilterTitle,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _reset,
                              child: Text(l10n.reportFilterReset),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        reportFilterSortCard(
                          l10n,
                          sort: _sort,
                          order: _order,
                          onSort: (key) => setState(() => _sort = key),
                          onOrder: (order) => setState(() => _order = order),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        reportFilterRangeCard(
                          context,
                          icon: Icons.vibration,
                          title: l10n.reportFilterIntensity,
                          value: _intensityFull
                              ? l10n.reportFilterAny
                              : l10n.reportFilterRange(
                                  Intensity.label(_intensity.start.round()),
                                  Intensity.label(_intensity.end.round()),
                                ),
                          values: _intensity,
                          min: _intensityMin,
                          max: _intensityMax,
                          divisions: 8,
                          labels: RangeLabels(
                            Intensity.label(_intensity.start.round()),
                            Intensity.label(_intensity.end.round()),
                          ),
                          onChanged: (v) => setState(() => _intensity = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        reportFilterRangeCard(
                          context,
                          icon: Icons.speed_outlined,
                          title: l10n.reportFilterMagnitude,
                          value: _magnitudeFull
                              ? l10n.reportFilterAny
                              : l10n.reportFilterRange(
                                  'M${_magnitude.start.toStringAsFixed(1)}',
                                  'M${_magnitude.end.toStringAsFixed(1)}',
                                ),
                          values: _magnitude,
                          min: _magMin,
                          max: _magMax,
                          divisions: 16,
                          labels: RangeLabels(
                            'M${_magnitude.start.toStringAsFixed(1)}',
                            'M${_magnitude.end.toStringAsFixed(1)}',
                          ),
                          onChanged: (v) => setState(() => _magnitude = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        reportFilterRangeCard(
                          context,
                          icon: Icons.vertical_align_bottom_outlined,
                          title: l10n.reportFilterDepth,
                          value: _depthFull
                              ? l10n.reportFilterAny
                              : l10n.reportFilterRange(
                                  l10n.reportFilterDepthKm(
                                    _depth.start.toStringAsFixed(0),
                                  ),
                                  _depth.end >= _depthCeil
                                      ? l10n.reportFilterAny
                                      : l10n.reportFilterDepthKm(
                                          _depth.end.toStringAsFixed(0),
                                        ),
                                ),
                          values: _depth,
                          min: _depthFloor,
                          max: _depthCeil,
                          divisions: 30,
                          labels: RangeLabels(
                            l10n.reportFilterDepthKm(
                              _depth.start.toStringAsFixed(0),
                            ),
                            _depth.end >= _depthCeil
                                ? l10n.reportFilterAny
                                : l10n.reportFilterDepthKm(
                                    _depth.end.toStringAsFixed(0),
                                  ),
                          ),
                          onChanged: (v) => setState(() => _depth = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        reportFilterDateCard(
                          l10n,
                          theme,
                          format: dateFmt,
                          dates: _dates,
                          onPick: _pickDates,
                          onClear: () => setState(() => _dates = null),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.lg + widget.systemPadding.bottom,
                    ),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.medium,
                        ),
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        ReportFilterSheetResult(query: _build(), search: true),
                      ),
                      child: Text(l10n.reportFilterApply),
                    ),
                  ),
                ],
              );
              return ValueListenableBuilder<double>(
                valueListenable: _extent,
                child: content,
                builder: (context, extent, content) {
                  final atTop = sheetExtentIsAtTop(extent);
                  final viewInsets = MediaQuery.viewInsetsOf(context);
                  final topInset = widget.systemPadding.top;
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle(
                      statusBarColor: atTop
                          ? colors.surface
                          : Colors.transparent,
                      statusBarIconBrightness:
                          theme.brightness == Brightness.dark
                          ? Brightness.light
                          : Brightness.dark,
                      statusBarBrightness: theme.brightness,
                    ),
                    // Sheet paints under the status bar; pad content only when
                    // flush so mid-height has no top gap (same as StationSheet).
                    child: SheetSurface(
                      flushTop: atTop,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: atTop ? topInset : 0,
                          bottom: viewInsets.bottom,
                        ),
                        child: content!,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
