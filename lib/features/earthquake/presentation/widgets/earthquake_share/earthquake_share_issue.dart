import 'package:dpip/core/error/failure.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report_snapshot.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

/// Why the sheet has no picture to share.
enum EarthquakeShareIssue {
  language,
  report,
  renderer,
  incompatible,
  coverage,
  timeout,
  failed;

  String message(AppLocalizations l10n) => switch (this) {
    EarthquakeShareIssue.language => l10n.reportShareUnsupportedLanguage,
    EarthquakeShareIssue.report => l10n.reportShareUnsupportedReport,
    EarthquakeShareIssue.renderer => l10n.reportShareRendererUnavailable,
    EarthquakeShareIssue.incompatible => l10n.reportShareRendererIncompatible,
    EarthquakeShareIssue.coverage => l10n.reportShareCoverageMessage,
    EarthquakeShareIssue.timeout => l10n.reportShareTimeout,
    EarthquakeShareIssue.failed => l10n.reportShareRenderFailed,
  };
}

/// The issue to show for [error], which a render or its preparation threw.
EarthquakeShareIssue earthquakeShareIssueFor(Object error) => switch (error) {
  EarthquakeShareIssue issue => issue,
  EarthquakeReportSourceException() => EarthquakeShareIssue.report,
  ReportPictureFailure(
    reason: ReportPictureFailureReason.basemapCoverageOutsideVerifiedRegion,
  ) =>
    EarthquakeShareIssue.coverage,
  ReportPictureFailure(reason: ReportPictureFailureReason.unavailable) =>
    EarthquakeShareIssue.renderer,
  ReportPictureFailure(
    reason: ReportPictureFailureReason.unsupportedAbi ||
        ReportPictureFailureReason.unsupportedFeature,
  ) =>
    EarthquakeShareIssue.incompatible,
  ReportPictureFailure(
    reason: ReportPictureFailureReason.invalidInput ||
        ReportPictureFailureReason.unsupportedVersion ||
        ReportPictureFailureReason.limitExceeded,
  ) =>
    EarthquakeShareIssue.report,
  _ => EarthquakeShareIssue.failed,
};
