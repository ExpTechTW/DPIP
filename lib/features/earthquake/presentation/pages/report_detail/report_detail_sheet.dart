import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_area_intensity.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_header.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_local_intensity.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_share_button.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_summary.dart';
import 'package:dpip/features/earthquake/presentation/widgets/cwa_isoseismal_entry.dart';
import 'package:dpip/features/earthquake/presentation/widgets/cwa_report_image.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// The draggable bottom sheet — mirrors the legacy `MorphingSheet`'s two
/// distinct layouts (not one continuously-revealed list): [peek] shows a
/// compact summary card, dragged past the midpoint swaps to the full
/// 詳細資訊 + 各地震度 + report-image content under a pinned "地震報告" header
/// that stays fixed while that content scrolls.
class ReportDetailSheet extends StatefulWidget {
  const ReportDetailSheet({
    super.key,
    required this.report,
    required this.expandedNotifier,
    required this.saver,
    required this.replayAvailable,
    required this.onShare,
  });

  final EarthquakeReport report;
  final VoidCallback onShare;

  /// Whether the archive probe found this report still replayable.
  final bool replayAvailable;

  /// Mirrors this sheet's collapsed/expanded state up to the page, so it can
  /// hide its floating back button while the sheet's own header has one.
  final ValueNotifier<bool> expandedNotifier;

  /// Where the report image goes when its save button is tapped.
  final ImageSaver saver;

  /// Collapsed height — sized to the compact summary card.
  static const double peek = 0.32;

  /// Alias kept for the map's bottom-inset framing (see `ReportDetailMap`).
  static const double rest = peek;

  static const double _expanded = 1.0;
  static const double _switchThreshold = (peek + _expanded) / 2;

  @override
  State<ReportDetailSheet> createState() => _ReportDetailSheetState();
}

class _ReportDetailSheetState extends State<ReportDetailSheet> {
  final ValueNotifier<double> _extent = ValueNotifier(ReportDetailSheet.peek);

  /// Programmatically collapses the sheet back to its [peek] state — used by
  /// the expanded header's back button, which folds the sheet down to the map
  /// rather than popping the page.
  final DraggableScrollableController _dragController =
      DraggableScrollableController();

  /// [_onNotification]
  ScrollController? _scrollController;
  bool _wasExpanded = false;

  @override
  void dispose() {
    _extent.dispose();
    _dragController.dispose();
    super.dispose();
  }

  void _collapse() {
    _dragController.animateTo(
      ReportDetailSheet.peek,
      duration: AppMotion.medium,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final report = widget.report;
    // Built once per State build, NOT inside the extent builder below: the
    // sheet's drag fires that builder on every frame, and these two subtrees
    // are the expensive halves — the expanded one regroups and sorts every
    // felt county/township on each call. Handing the builder the *same*
    // widget instances lets Element.updateChild short-circuit the whole
    // subtree per drag frame; only the Opacity/header shells re-run.
    final expandedContent = _expandedContent(context, report);
    final peekContent = _peekContent(context, report);

    return Align(
      alignment: Alignment.bottomCenter,
      child: NotificationListener<DraggableScrollableNotification>(
        onNotification: (notification) {
          _extent.value = notification.extent;
          final expanded =
              notification.extent >= ReportDetailSheet._switchThreshold;
          widget.expandedNotifier.value = expanded;
          if (_wasExpanded && !expanded) {
            _scrollController?.jumpTo(0);
          }
          _wasExpanded = expanded;
          return false;
        },
        child: DraggableScrollableSheet(
          controller: _dragController,
          initialChildSize: ReportDetailSheet.peek,
          minChildSize: ReportDetailSheet.peek,
          maxChildSize: ReportDetailSheet._expanded,
          snap: true,
          builder: (context, scrollController) {
            _scrollController = scrollController;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.topSheet,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 16,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: AppRadius.topSheet,
                child: ValueListenableBuilder<double>(
                  valueListenable: _extent,
                  builder: (context, extent, _) {
                    final expanded =
                        extent >= ReportDetailSheet._switchThreshold;
                    final atTop = extent >= ReportDetailSheet._expanded - 0.02;
                    final revealProgress =
                        ((extent - ReportDetailSheet.peek) /
                                (ReportDetailSheet._expanded -
                                    ReportDetailSheet.peek))
                            .clamp(0.0, 1.0);
                    final peekOpacity = 1 - revealProgress;
                    return Column(
                      children: [
                        if (expanded)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                            child: _ExpandedHeader(
                              atTop: atTop,
                              onBack: _collapse,
                              onShare: widget.onShare,
                            ),
                          ),
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              expanded ? 0 : AppSpacing.md,
                              AppSpacing.lg,
                              AppSpacing.xl +
                                  MediaQuery.paddingOf(context).bottom,
                            ),
                            children: [
                              Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  Opacity(
                                    opacity: revealProgress,
                                    child: IgnorePointer(
                                      ignoring: !expanded,
                                      child: expandedContent,
                                    ),
                                  ),
                                  if (peekOpacity > 0)
                                    Opacity(
                                      opacity: peekOpacity,
                                      child: IgnorePointer(
                                        ignoring: expanded,
                                        child: peekContent,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _peekContent(BuildContext context, EarthquakeReport report) =>
      ReportPeekSummary(report: report);

  Widget _expandedContent(BuildContext context, EarthquakeReport report) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReportHeader(report: report, replayAvailable: widget.replayAvailable),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(l10n.reportDetailInfo),
          ReportInfoCard(report: report),
          ReportLocalIntensitySection(report: report),
          if (report.list.isNotEmpty)
            ReportAreaIntensitySection(report: report),
          SectionHeader(l10n.reportDetailImage),
          _ReportImageCard(report: report, saver: widget.saver),
          CwaContourMaps(reportId: report.id, saver: widget.saver),
        ],
      ),
    );
  }
}

/// The expanded sheet's pinned header — appears only once dragged up (matches
/// the legacy `MorphingSheet.fullBuilder`'s `SliverAppBar`) and then stays
/// fixed above the scroll body while the 詳細資訊 content scrolls underneath:
/// a back button at the left and the "地震報告" title, flush at the top when
/// the sheet is fully extended. The page's floating back button hides itself
/// whenever this is showing (see [ReportDetailPage]), so there's never more
/// than one on screen.
///
/// Its back button **collapses** the sheet back to the map ([onBack]), not
/// pops the page — the floating button is what leaves (and only it is visible
/// in the collapsed state), so each state has exactly one sensible action.
class _ExpandedHeader extends StatelessWidget {
  const _ExpandedHeader({
    required this.atTop,
    required this.onBack,
    required this.onShare,
  });

  final VoidCallback onShare;

  /// Whether the sheet is flush with the screen top — adds the status-bar
  /// inset back as padding so the row doesn't render underneath it.
  final bool atTop;

  /// Collapses the sheet to its peek state (showing the epicentre-intensity
  /// map), replacing the page-pop the floating back button does.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final topInset = atTop ? MediaQuery.paddingOf(context).top : 0.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.sm,
        topInset + AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.arrow_back), onPressed: onBack),
          Expanded(
            child: Text(
              l10n.reportDetailTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // Balances the leading back button so the title stays centred.
          SizedBox(
            width: 48,
            child: Center(child: ReportShareButton(onTap: onShare)),
          ),
        ],
      ),
    );
  }
}

/// 地震報告圖 — CWA's rendered report image; falls back to a plain message when
/// it hasn't been generated yet or fails to load.
///
/// The bytes go through `ApiClient.getBytesAbsolute`, so the shared ETag store
/// caches the picture like any map tile — `Image.network` would hit Flutter's
/// image pipeline, which has no SQLite store behind it and refetches on every
/// visit.
/// The save action sits on the image itself rather than beside the section
/// header: it only means anything once the bytes are here, and a header action
/// would have to explain why it is disabled while the picture loads.
class _ReportImageCard extends StatelessWidget {
  const _ReportImageCard({required this.report, required this.saver});

  final EarthquakeReport report;
  final ImageSaver saver;

  @override
  Widget build(BuildContext context) => CwaReportImage(
    key: ValueKey(report.reportImageUrl),
    url: report.reportImageUrl,
    fileName: 'dpip-earthquake-${report.id}.png',
    unavailableMessage: AppLocalizations.of(context)
        .reportDetailImageUnavailable,
    saver: saver,
  );
}
