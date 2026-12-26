import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_county_intensity.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_intensity_groups.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// How [ReportAreaIntensitySection] orders 各地震度: grouped by felt intensity
/// level (the default, bands all counties sharing a level together) or one
/// row per county, worst-hit county first.
enum _AreaSortMode { byIntensity, byCounty }

/// 各地震度 with a sort-mode toggle in its [SectionHeader] — switches between
/// [ReportIntensityGroupedCard] (grouped by intensity level) and
/// [ReportCountySortedCard] (flat, one row per county).
class ReportAreaIntensitySection extends StatefulWidget {
  const ReportAreaIntensitySection({super.key, required this.report});

  final EarthquakeReport report;

  @override
  State<ReportAreaIntensitySection> createState() =>
      _ReportAreaIntensitySectionState();
}

class _ReportAreaIntensitySectionState
    extends State<ReportAreaIntensitySection> {
  _AreaSortMode _mode = _AreaSortMode.byIntensity;

  void _toggleMode() {
    setState(() {
      _mode = _mode == _AreaSortMode.byIntensity
          ? _AreaSortMode.byCounty
          : _AreaSortMode.byIntensity;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The tooltip/icon describe the mode a tap switches *to*, not the current
    // one — the standard button-label convention (says what it does).
    final (IconData icon, String label) = _mode == _AreaSortMode.byIntensity
        ? (Icons.sort_by_alpha, l10n.reportDetailSortByCounty)
        : (Icons.sort, l10n.reportDetailSortByIntensity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          l10n.reportDetailAreaIntensity,
          trailing: IconButton(
            icon: Icon(icon),
            tooltip: label,
            onPressed: _toggleMode,
          ),
        ),
        switch (_mode) {
          _AreaSortMode.byIntensity => ReportIntensityGroupedCard(
            groups: buildReportIntensityGroups(widget.report),
          ),
          _AreaSortMode.byCounty => ReportCountySortedCard(
            report: widget.report,
          ),
        },
      ],
    );
  }
}
