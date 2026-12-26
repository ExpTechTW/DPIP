import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart' as geo;
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/intensity/intensity_badge.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// 所在地的震度 — one row per [RegionStore] area (GPS 所在地 + saved townships),
/// each showing that location's felt intensity in [report], or a "no data"
/// message when its county isn't in the report at all. Hidden entirely when
/// no area has a resolvable code (no GPS fix yet and nothing saved).
class ReportLocalIntensitySection extends StatelessWidget {
  const ReportLocalIntensitySection({super.key, required this.report});

  final EarthquakeReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final directory = context.read<TownDirectory>();
    final regionStore = context.watch<RegionStore>();

    final rows = <(bool isCurrent, Town town)>[];
    for (final area in regionStore.areas) {
      final (isCurrent, code) = switch (area) {
        CurrentArea(:final code) => (true, code),
        SavedArea(:final code) => (false, code),
        NationwideArea() => (false, null),
      };
      if (code == null) continue;
      final town = directory.byCode(code);
      if (town != null) rows.add((isCurrent, town));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(l10n.reportDetailLocalIntensity),
        Material(
          color: colors.surfaceContainer,
          borderRadius: AppRadius.medium,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _LocalIntensityRow(
                  isCurrent: rows[i].$1,
                  town: rows[i].$2,
                  result: _nearestFeltIntensity(report, rows[i].$2, directory),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A felt reading found for a [ReportLocalIntensitySection] row: the nearest
/// station within the location's own county, and its intensity presentation
/// (via [Intensity.displayForReport], so a pre-2020 舊制 report's plain `5`/
/// `6` label prints correctly instead of `5⁻`/`6⁻`).
typedef _LocalIntensityResult = ({
  String stationName,
  IntensityPresentation presentation,
});

/// The felt intensity nearest to [town] within [report] — null when
/// [report]'s felt-area list doesn't include [town]'s county at all (that
/// list only ever contains counties with at least one felt reading, so a
/// missing county means "no data here", not "checked and found nothing"),
/// or when none of that county's stations actually resolve to [town]'s own
/// township. Otherwise, the nearest of [town]'s township's stations by
/// straight-line distance to its centroid stands in for "your township's
/// reading" — the report's town-level keys are station names (sometimes
/// landmarks, not administrative townships), so each candidate is reverse-
/// geocoded via [directory] and matched by township code rather than by
/// name. A same-county-but-different-township station is never close
/// enough to substitute — 花蓮縣, say, runs the whole east coast, so a lone
/// reading up at 秀林鄉和平 says nothing about 西寶.
///
/// Cached per report, town and directory. The page rebuilds the section for
/// reasons that do not change any of the three — a sheet drag, a map camera —
/// and [TownDirectory.nearest] walks the county's stations each time.
final Expando<Map<String, _LocalIntensityResult?>> _localIntensityCache =
    Expando<Map<String, _LocalIntensityResult?>>();

_LocalIntensityResult? _nearestFeltIntensity(
  EarthquakeReport report,
  Town town,
  TownDirectory directory,
) {
  final cache = _localIntensityCache[report] ??= {};
  // Null is a real answer ("this township has no felt reading"), so the key's
  // presence is the hit, not the value.
  final key = '${identityHashCode(directory)}:${town.code}';
  if (cache.containsKey(key)) return cache[key];
  final result = _resolveNearestFeltIntensity(report, town, directory);
  cache[key] = result;
  return result;
}

_LocalIntensityResult? _resolveNearestFeltIntensity(
  EarthquakeReport report,
  Town town,
  TownDirectory directory,
) {
  final area = report.list[town.cityName];
  if (area == null || area.town.isEmpty) return null;
  final here = geo.LatLng(town.lat, town.lng);
  MapEntry<String, StationIntensity>? nearest;
  var nearestDistance = double.infinity;
  for (final entry in area.town.entries) {
    final station = entry.value;
    final stationTown = directory.nearest(station.latitude, station.longitude);
    if (stationTown?.code != town.code) continue;
    final distance = here.distanceTo(
      geo.LatLng(station.latitude, station.longitude),
    );
    if (distance < nearestDistance) {
      nearestDistance = distance;
      nearest = entry;
    }
  }
  if (nearest == null) return null;
  return (
    stationName: nearest.key,
    presentation: Intensity.displayForReport(
      nearest.value.intensity,
      report.originTimeUtc,
    ),
  );
}

class _LocalIntensityRow extends StatelessWidget {
  const _LocalIntensityRow({
    required this.isCurrent,
    required this.town,
    required this.result,
  });

  final bool isCurrent;
  final Town town;
  final _LocalIntensityResult? result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Icon(
            isCurrent ? Icons.my_location : Icons.push_pin_outlined,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              town.fullName,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (result case final result?)
            IntensityBadge(
              label: result.presentation.label,
              color: IntensityColors.discrete(result.presentation.colorLevel),
              size: 36,
            )
          else
            Text(
              l10n.reportDetailLocalIntensityUnavailable,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
