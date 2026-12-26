import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_title.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/seismic/report_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// `yyyy/MM/dd HH:mm:ss` for the origin time — the peek summary and the info
/// card both print it. Numeric only, so no locale symbol data is needed, and
/// one parsed pattern instead of one per build: `DateFormat(...)` parses its
/// pattern on construction, which the peek summary re-ran on every rebuild.
final DateFormat _originTimeFormat = DateFormat('yyyy/MM/dd HH:mm:ss');

/// The collapsed sheet's compact summary — eyebrow/location/time to the left,
/// a large intensity badge to the right, then a magnitude/depth stat row.
/// Mirrors the legacy `MorphingSheet.partialBuilder` layout exactly.
class ReportPeekSummary extends StatelessWidget {
  const ReportPeekSummary({super.key, required this.report});

  final EarthquakeReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final presentation = Intensity.displayForReport(
      report.maxIntensity,
      report.originTimeUtc,
    );
    final taipei = AppTime.taipei(report.originTimeUtc);
    final time = _originTimeFormat.format(taipei);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ReportTitle(
                report: report,
                locationWeight: FontWeight.w600,
                time: time,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            IntensityBadge(
              label: presentation.label,
              color: IntensityColors.discrete(presentation.colorLevel),
              size: 56,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _PeekStat(
                label: l10n.reportDetailMagnitude,
                value: l10n.reportListMagnitude(
                  report.magnitude.toStringAsFixed(1),
                ),
              ),
            ),
            Expanded(
              child: _PeekStat(
                label: l10n.reportDetailDepth,
                value: l10n.reportFilterDepthKm(
                  report.depth.toStringAsFixed(1),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PeekStat extends StatelessWidget {
  const _PeekStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// 發震時間 / 震央座標 / 地震規模 / 震源深度 as a bordered info card.
class ReportInfoCard extends StatelessWidget {
  const ReportInfoCard({super.key, required this.report});

  final EarthquakeReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final taipei = AppTime.taipei(report.originTimeUtc);
    final originTime = _originTimeFormat.format(taipei);
    final coordinates =
        '${report.latitude.toStringAsFixed(2)}°N・'
        '${report.longitude.toStringAsFixed(2)}°E';

    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _InfoRow(label: l10n.reportDetailOriginTime, value: originTime),
          const Divider(height: 1),
          _InfoRow(label: l10n.reportDetailEpicenter, value: coordinates),
          const Divider(height: 1),
          _InfoRow(
            label: l10n.reportDetailMagnitude,
            value: l10n.reportListMagnitude(
              report.magnitude.toStringAsFixed(1),
            ),
            dotColor: MagnitudeColors.of(report.magnitude),
          ),
          const Divider(height: 1),
          _InfoRow(
            label: l10n.reportDetailDepth,
            value: l10n.reportFilterDepthKm(report.depth.toStringAsFixed(1)),
            dotColor: DepthColors.of(report.depth),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.dotColor});

  final String label;
  final String value;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          if (dotColor != null) ...[
            LegendDot(color: dotColor!),
            const SizedBox(width: AppSpacing.sm),
          ],
          Text(
            value,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
