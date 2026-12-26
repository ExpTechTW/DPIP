import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:material_ui/material_ui.dart';

/// 各地震度, one row per county (依縣市排序) — the [ReportAreaIntensitySection]'s
/// other sort mode. Unlike [ReportIntensityGroupedCard] (which bands *all*
/// counties sharing an intensity level together), this keeps each county as its
/// own row, ordered by that county's own worst intensity first. Each county gets
/// its own colour-coded chip per felt town (no shared band colour to lean on
/// here), sorted by intensity descending within the county.
class ReportCountySortedCard extends StatelessWidget {
  const ReportCountySortedCard({super.key, required this.report});

  final EarthquakeReport report;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final counties = report.list.entries.toList()..sort(_byCountyIntensityDesc);
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < counties.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _CountyChipsRow(
              countyName: counties[i].key,
              area: counties[i].value,
              originTimeUtc: report.originTimeUtc,
            ),
          ],
        ],
      ),
    );
  }
}

class _CountyChipsRow extends StatelessWidget {
  const _CountyChipsRow({
    required this.countyName,
    required this.area,
    required this.originTimeUtc,
  });

  final String countyName;
  final AreaIntensity area;

  /// The report's origin time — [Intensity.displayForReport] needs it to
  /// tell a pre-2020 舊制 report's wire `5`/`6` from a 新制 report's.
  final DateTime originTimeUtc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final towns = area.town.entries.toList()..sort(_byTownIntensityDesc);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            countyName,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final MapEntry(key: townName, value: town) in towns)
                _TownChip(
                  townName: townName,
                  presentation: Intensity.displayForReport(
                    town.intensity,
                    originTimeUtc,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Highest intensity first; ties broken by name so the order is stable.
int _byTownIntensityDesc(
  MapEntry<String, StationIntensity> a,
  MapEntry<String, StationIntensity> b,
) {
  final byIntensity = b.value.intensity.compareTo(a.value.intensity);
  return byIntensity != 0 ? byIntensity : a.key.compareTo(b.key);
}

/// Highest (county-level) intensity first; ties broken by name so the order
/// is stable — the worst-hit county leads [ReportCountySortedCard].
int _byCountyIntensityDesc(
  MapEntry<String, AreaIntensity> a,
  MapEntry<String, AreaIntensity> b,
) {
  final byIntensity = b.value.intensity.compareTo(a.value.intensity);
  return byIntensity != 0 ? byIntensity : a.key.compareTo(b.key);
}

/// A single felt town/area — colour-coded by its own intensity (no group
/// colour to borrow here, unlike the intensity-grouped mode's rows).
class _TownChip extends StatelessWidget {
  const _TownChip({required this.townName, required this.presentation});

  final String townName;
  final IntensityPresentation presentation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = presentation.label;
    final color = IntensityColors.discrete(presentation.colorLevel);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color),
        borderRadius: AppRadius.small,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: AppRadius.small,
              ),
              child: Center(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color:
                        ThemeData.estimateBrightnessForColor(color) ==
                            Brightness.dark
                        ? Colors.white
                        : Colors.black87,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(townName, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}
