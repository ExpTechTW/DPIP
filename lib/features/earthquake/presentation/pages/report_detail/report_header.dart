import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_title.dart';
import 'package:dpip/features/earthquake/replay_eew_probe.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Intensity badge + numbered/local-felt eyebrow + location — the expanded
/// sheet's header, with a filled chip opening the official CWA report page.
class ReportHeader extends StatelessWidget {
  const ReportHeader({
    super.key,
    required this.report,
    required this.replayAvailable,
  });

  final EarthquakeReport report;

  /// Whether the page's archive probe found this report still replayable.
  final bool replayAvailable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final presentation = Intensity.displayForReport(
      report.maxIntensity,
      report.originTimeUtc,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IntensityBadge(
              label: presentation.label,
              color: IntensityColors.discrete(presentation.colorLevel),
              size: 56,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: ReportTitle(
                report: report,
                locationWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ActionChip(
              avatar: Icon(
                Icons.open_in_new,
                size: 16,
                color: colors.onPrimary,
              ),
              label: Text(l10n.reportDetailOpenReport),
              backgroundColor: colors.primary,
              labelStyle: TextStyle(color: colors.onPrimary),
              side: BorderSide(color: colors.primary),
              onPressed: () => _openReportPage(context),
            ),
            if (replayAvailable)
              ActionChip(
                avatar: const Icon(Icons.replay, size: 16),
                label: Text(l10n.reportDetailReplay),
                onPressed: () => _openReplay(context),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openReportPage(BuildContext context) async {
    try {
      await launchUrl(report.reportUrl, mode: LaunchMode.externalApplication);
    } catch (e, st) {
      Log.handle(e, st, 'open report page failed: ${report.reportUrl}');
    }
  }

  void _openReplay(BuildContext context) {
    // [replayLeadIn] before the report's origin time — the replay page needs
    // the same constant to recover the origin for its availability probe.
    final replayTimestamp =
        report.originTimeUtc.millisecondsSinceEpoch -
        replayLeadIn.inMilliseconds;
    context.pushNamed(
      AppRoutes.earthquakeReplay,
      pathParameters: {'id': report.id},
      queryParameters: {'t': '$replayTimestamp'},
    );
  }
}
