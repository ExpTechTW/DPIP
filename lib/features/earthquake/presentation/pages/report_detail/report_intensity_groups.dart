import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:material_ui/material_ui.dart';

/// One 震度 level's counties (縣市) and, per county, the felt area/town names —
/// grouping by colour level first (highest first), not by county, mirrors
/// the reference report layout: the level is stated once per group instead
/// of once per chip. [label] is the group's display text — the plain digit
/// for a pre-2020 舊制 report's remapped `5`/`6` (see
/// [Intensity.displayForReport]), [Intensity.label] otherwise.
class ReportIntensityGroup {
  const ReportIntensityGroup({
    required this.colorLevel,
    required this.label,
    required this.counties,
  });

  final int colorLevel;
  final String label;
  final List<ReportCountyAreas> counties;
}

/// One county's felt area/town names at its parent [ReportIntensityGroup]'s
/// level.
class ReportCountyAreas {
  const ReportCountyAreas({required this.countyName, required this.areaNames});

  final String countyName;
  final List<String> areaNames;
}

/// Regroups the report's county→town map by colour level (highest first,
/// via [Intensity.displayForReport] so a pre-2020 舊制 report groups/colours
/// correctly), then by county, preserving each county's/town's original
/// (API) order within that.
List<ReportIntensityGroup> buildReportIntensityGroups(EarthquakeReport report) {
  final byLevel = <int, Map<String, List<String>>>{};
  final labelByLevel = <int, String>{};
  for (final MapEntry(key: countyName, value: area) in report.list.entries) {
    for (final MapEntry(key: townName, value: town) in area.town.entries) {
      final presentation = Intensity.displayForReport(
        town.intensity,
        report.originTimeUtc,
      );
      labelByLevel[presentation.colorLevel] = presentation.label;
      byLevel
          .putIfAbsent(presentation.colorLevel, () => {})
          .putIfAbsent(countyName, () => [])
          .add(townName);
    }
  }
  final levels = byLevel.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final level in levels)
      ReportIntensityGroup(
        colorLevel: level,
        label: labelByLevel[level]!,
        counties: [
          for (final MapEntry(key: countyName, value: areaNames)
              in byLevel[level]!.entries)
            ReportCountyAreas(countyName: countyName, areaNames: areaNames),
        ],
      ),
  ];
}

/// 各地震度 — grouped by felt intensity (highest first), not by county: each
/// [ReportIntensityGroup] states its level once in a left-hand column via
/// [IntensityBadge], with every county (bold) and its felt areas listed to
/// the right, left-to-right/top-to-bottom.
class ReportIntensityGroupedCard extends StatelessWidget {
  const ReportIntensityGroupedCard({super.key, required this.groups});

  final List<ReportIntensityGroup> groups;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < groups.length; i++)
            _IntensityGroupRow(group: groups[i]),
        ],
      ),
    );
  }
}

/// One 震度 level's band — a background wash of its palette [IntensityColors]
/// colour (strongest at the top, fading as intensity drops down the card)
/// stands in for the vertical divider line a plain list would need, reading
/// as a single severity gradient at a glance (the broadcast-graphic
/// convention this section's reference design followed).
class _IntensityGroupRow extends StatelessWidget {
  const _IntensityGroupRow({required this.group});

  final ReportIntensityGroup group;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = group.label;
    final color = IntensityColors.discrete(group.colorLevel);

    return DecoratedBox(
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14)),
      child: Row(
        // .start, not the default (center) or .stretch — the badge is a
        // fixed-size square ([IntensityBadge]) that should sit at the top of
        // the group, not centred down a tall multi-county block (and
        // .stretch would force-tallen it to match the county column instead).
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: IntensityBadge(label: label, color: color, size: 40),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < group.counties.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: AppSpacing.md,
                      endIndent: AppSpacing.md,
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  _CountyAreasRow(county: group.counties[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountyAreasRow extends StatelessWidget {
  const _CountyAreasRow({required this.county});

  final ReportCountyAreas county;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          Text(
            county.countyName,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            // l10n-ignore: CJK enumeration comma (頓號) joining names, not display text itself.
            county.areaNames.join('、'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
