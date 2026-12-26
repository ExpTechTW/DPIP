/// CWA contour maps for a numbered report, drawn like the report image:
/// a section title, the picture, and a save button on the picture.
///
/// Placed after the report image in the report sheet.
/// Local felt reports have no numbered contour products.
library;

import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/widgets/cwa_report_image.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

class CwaContourMaps extends StatelessWidget {
  const CwaContourMaps({
    super.key,
    required this.reportId,
    required this.saver,
  });

  final String reportId;
  final ImageSaver saver;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final suffix in const ['i', 'a', 'v'])
          _CwaContourSection(
            reportId: reportId,
            suffix: suffix,
            title: _titleFor(AppLocalizations.of(context), suffix),
            saver: saver,
          ),
      ],
    );
  }
}

String _titleFor(AppLocalizations l10n, String suffix) => switch (suffix) {
  'a' => l10n.reportDetailPgaMap,
  'v' => l10n.reportDetailPgvMap,
  _ => l10n.reportDetailIntensityMap,
};

class _CwaContourSection extends StatelessWidget {
  const _CwaContourSection({
    required this.reportId,
    required this.suffix,
    required this.title,
    required this.saver,
  });

  final String reportId;
  final String suffix;
  final String title;
  final ImageSaver saver;

  @override
  Widget build(BuildContext context) {
    final url = EarthquakeReport.contourImageUrl(reportId, suffix);
    if (url == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title),
        CwaReportImage(
          key: ValueKey(url),
          url: url,
          fileName: 'dpip-cwa-$suffix-$reportId.png',
          unavailableMessage: switch (suffix) {
            'a' => AppLocalizations.of(context).reportDetailPgaMapUnavailable,
            'v' => AppLocalizations.of(context).reportDetailPgvMapUnavailable,
            _ => AppLocalizations.of(
              context,
            ).reportDetailIntensityMapUnavailable,
          },
          saver: saver,
        ),
      ],
    );
  }
}
