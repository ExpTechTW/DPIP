/// Full report detail — the app's own map (epicentre + per-town intensity
/// dots) with a swipe-up sheet for 詳細資訊 + 各地震度, opened from a
/// [ReportListPage] catalogue row.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/features/earthquake/domain/report/report_repository.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_detail_map.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/async/async_view.dart';
import 'package:dpip/shared/widgets/async/error_view.dart';
import 'package:dpip/shared/widgets/frosted_surface.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Fetches and shows the full report for [reportId] — epicentre, magnitude,
/// depth, and the per-area/town felt-intensity breakdown.
///
/// No persistent app bar: the map fills the whole page behind a floating back
/// button (peek state); a pinned "地震報告" header — with its own back button —
/// only appears once the sheet is dragged up to its expanded content (see
/// [ReportDetailSheet]) and stays fixed while that content scrolls, matching
/// the legacy app, where that title bar was part of the sheet's full state,
/// not the page chrome. Exactly one back button is ever on screen:
/// [_sheetExpanded] toggles which one, so expanding the sheet hides the
/// floating button instead of stacking both.
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({super.key, required this.reportId, this.imageSaver});

  /// The report id (e.g. `115053-2026-0731-005836`), from the route's `:id`.
  final String reportId;

  /// Saves the report image; null means the platform's own saver.
  ///
  /// A test seam, not a product switch: `dart:io`'s `Platform` answers for the
  /// machine the test runs on, so a widget test could otherwise only ever see
  /// the unsupported saver and prove nothing about the button.
  final ImageSaver? imageSaver;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final ValueNotifier<bool> _sheetExpanded = ValueNotifier(false);

  /// Resolved once: the platform saver opens no resource until it is used, and
  /// rebuilding the card must not replace the object under it.
  late final ImageSaver _imageSaver = widget.imageSaver ?? createImageSaver();

  /// Guards the bounce below — the error builder runs on every rebuild, and a
  /// second `pop` would take the list away too.
  bool _leaving = false;

  /// Sends the reader back to the list when the report does not exist.
  ///
  /// A 404 here is a real case, not a defensive one: a notification deep-links
  /// by id, and CWA withdraws and renumbers reports. Leaving a retry button on
  /// screen for it is offering an action that cannot ever succeed.
  ///
  /// Only 404. A timeout or a 5xx keeps the retry, because those do come back.
  void _leaveForList() {
    if (_leaving) return;
    _leaving = true;
    final reportId = widget.reportId;
    // After the frame: this runs from inside a build, where navigating is not
    // allowed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.reportId != reportId) return;
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.maybeOf(context);
      final router = GoRouter.of(context);
      // The report route is nested under the list, so `pop` lands there — the
      // deep-linked stack has the list under it. `goNamed` covers the case
      // where it somehow does not.
      if (router.canPop()) {
        router.pop();
      } else {
        router.goNamed(AppRoutes.earthquake);
      }
      messenger?.showSnackBar(SnackBar(content: Text(l10n.reportNotFound)));
    });
  }

  @override
  void didUpdateWidget(covariant ReportDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reportId == oldWidget.reportId) return;
    _leaving = false;
    _sheetExpanded.value = false;
  }

  @override
  void dispose() {
    _sheetExpanded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = context.read<EarthquakeShareSource>();
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: AsyncView<SourcedEarthquakeReport>(
              key: ValueKey(widget.reportId),
              future: () => source.getDetailWithSource(widget.reportId),
              builder: (context, detail) => ReportDetailMap(
                report: detail.report,
                source: detail.source,
                sheetExpanded: _sheetExpanded,
                imageSaver: _imageSaver,
              ),
              error: (context, failure, retry) {
                if (failure is NotFoundFailure) {
                  Log.warning(
                    'report ${widget.reportId} not found — returning to the list',
                  );
                  _leaveForList();
                  return const Center(child: CircularProgressIndicator());
                }
                // Everything else keeps AsyncView's own retry state.
                return ErrorView(
                  headline: AppLocalizations.of(context).commonFetchFailed,
                  onRetry: retry,
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ValueListenableBuilder<bool>(
                  valueListenable: _sheetExpanded,
                  builder: (context, expanded, child) =>
                      expanded ? const SizedBox.shrink() : child!,
                  child: FrostedSurface(
                    borderRadius: AppRadius.large,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => context.pop(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
