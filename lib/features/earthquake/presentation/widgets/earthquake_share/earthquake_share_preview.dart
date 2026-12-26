import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_motion.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:material_ui/material_ui.dart';

/// A decoded picture and the format it was rendered in.
typedef EarthquakeSharePreview = ({ui.Image image, EqShareFormat format});

/// What went wrong instead of the picture, with a way out where there is one.
/// A null [onInformationCard] disables its button; a null [onRetry] hides the
/// retry.
Widget earthquakeShareProblem(
  BuildContext context, {
  required String message,
  required bool coverage,
  required bool offerInformationCard,
  required VoidCallback? onInformationCard,
  required VoidCallback? onRetry,
}) {
  final l10n = AppLocalizations.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (coverage) ...[
        Semantics(
          header: true,
          child: Text(
            l10n.reportShareCoverageTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      Semantics(liveRegion: true, child: Text(message)),
      if (offerInformationCard)
        TextButton(
          onPressed: onInformationCard,
          child: Text(l10n.reportShareSwitchToInformationCard),
        ),
      if (onRetry != null)
        TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
    ],
  );
}

/// The last decoded picture, or the loading mark before there is one.
/// [current] is false while a newer selection is still rendering.
Widget earthquakeSharePicture(
  BuildContext context,
  EarthquakeSharePreview? preview, {
  required bool current,
}) {
  final l10n = AppLocalizations.of(context);
  return Center(
    child: preview == null
        ? earthquakeShareReducesMotion(context)
              ? Icon(
                  Icons.hourglass_empty_rounded,
                  semanticLabel: l10n.commonLoading,
                )
              : CircularProgressIndicator(semanticsLabel: l10n.commonLoading)
        : Semantics(
            image: true,
            liveRegion: true,
            // Keep the label constant across pending selections. It changes
            // only once when updating starts and once when the PNG is ready.
            label: current
                ? l10n.reportSharePreview
                : l10n.reportSharePreviewUpdating,
            child: AspectRatio(
              aspectRatio: preview.format.width / preview.format.height,
              child: RawImage(image: preview.image, fit: BoxFit.contain),
            ),
          ),
  );
}
