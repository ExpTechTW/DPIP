import 'dart:math' as math;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_image_save_feedback.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How an export ended. A failed save is reported as an
/// [ImageSaveFailureReason] instead.
enum EarthquakeShareFeedback {
  saved,
  copied,
  copyFailed,
  shareFailed,
  instagramOpened,
  instagramUnavailable,
  instagramLaunchFailed,
}

/// The message for [feedback], an [EarthquakeShareFeedback] or an
/// [ImageSaveFailureReason], shown over the preview and at most [maxHeight]
/// high.
SnackBar earthquakeShareFeedbackSnackBar(
  BuildContext context,
  Object feedback, {
  required double maxHeight,
}) {
  final l10n = AppLocalizations.of(context);
  final message = _message(feedback, l10n);
  final settings =
      feedback == ImageSaveFailureReason.permissionSettingsRequired;
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    showCloseIcon: true,
    margin: EdgeInsets.zero,
    padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg),
    persist: settings || MediaQuery.accessibleNavigationOf(context),
    content: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            if (settings)
              TextButton(
                onPressed: openAppSettingsPage,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.inversePrimary,
                ),
                child: Text(l10n.permissionOpenSettings),
              ),
          ],
        ),
      ),
    ),
  );
}

String _message(Object feedback, AppLocalizations l10n) => switch (feedback) {
  EarthquakeShareFeedback.saved => l10n.reportDetailImageSaved,
  EarthquakeShareFeedback.copied => l10n.reportShareCopied,
  EarthquakeShareFeedback.copyFailed => l10n.reportShareCopyFailed,
  ImageSaveFailureReason reason => reason.message(l10n),
  EarthquakeShareFeedback.instagramOpened => l10n.reportShareInstagramOpened,
  EarthquakeShareFeedback.instagramUnavailable =>
    l10n.reportShareInstagramUnavailable,
  EarthquakeShareFeedback.instagramLaunchFailed =>
    l10n.reportShareInstagramLaunchFailed,
  EarthquakeShareFeedback.shareFailed => l10n.reportShareExportFailed,
  _ => throw StateError('Unexpected share feedback'),
};

/// The height to keep in the preview for [reason], shown at [width].
///
/// Reserve space before selection, including the close target. A large
/// text size can otherwise push the last line below the preview on a
/// short screen. Longer export errors can still scroll independently.
double earthquakeShareFeedbackHeight(
  BuildContext context,
  double width,
  String reason,
) {
  final painter = TextPainter(
    text: TextSpan(text: reason, style: Theme.of(context).textTheme.bodyMedium),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.localeOf(context),
  );
  try {
    painter.layout(
      maxWidth: math.max(
        0,
        width - AppSpacing.lg - kMinInteractiveDimension - AppSpacing.xs,
      ),
    );
    return math.max(
      3 * kMinInteractiveDimension,
      painter.height.ceilToDouble() + 2 * AppSpacing.md,
    );
  } finally {
    painter.dispose();
  }
}
