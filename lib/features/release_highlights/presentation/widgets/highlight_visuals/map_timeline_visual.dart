/// The `map_timeline` highlight: the location track's sheet and its file.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/track/track_csv.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals/highlight_mini_tag.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows `LocationTrackSheet`'s real controls, timeline rail anatomy, and
/// `track_csv.dart`'s exact `t,lat,lng` wire format without invented trips.
class MapTimelineVisual extends StatelessWidget {
  const MapTimelineVisual({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // LocationTrackSheet header + mutually-exclusive range selector pills.
        _sheetHeader(theme, l10n),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeDay,
              selected: true,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeWeek,
              selected: false,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeMonth,
              selected: false,
            ),
            _RangeSpecimenPill(
              label: l10n.locationTrackRangeAll,
              selected: false,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Authentic timeline rail anatomy + real .csv.gz export/import spec.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Timeline stay / trip rail (no fabricated times or distances).
              Expanded(flex: 11, child: _timelineRail(colors, l10n)),
              const SizedBox(width: AppSpacing.sm),
              // Real .csv.gz wire schema from lib/core/geo/track/track_csv.dart.
              Expanded(flex: 10, child: _csvPanel(theme, l10n)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        // Real on-device privacy notice.
        Row(
          children: [
            Icon(Icons.lock_outline, size: 13, color: colors.onSurfaceVariant),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                l10n.mapLayerLocationTrackSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The LocationTrackSheet header row.
  Widget _sheetHeader(ThemeData theme, AppLocalizations l10n) {
    final colors = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: AppRadius.small,
          ),
          child: Icon(
            Icons.timeline,
            size: 16,
            color: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.mapLayerLocationTrack,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const Icon(Icons.fullscreen, size: 18),
      ],
    );
  }

  /// The stay / trip rail.
  Widget _timelineRail(ColorScheme colors, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StayAnatomyRow(label: l10n.locationTrackStayLabel),
        Padding(
          padding: const EdgeInsets.only(left: 9),
          child: Row(
            children: [
              SizedBox(
                width: 2,
                height: 36,
                child: CustomPaint(
                  painter: _VerticalDottedPainter(
                    color: colors.primary.withValues(alpha: 0.6),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    HighlightMiniTag(
                      icon: Icons.directions_walk,
                      label: l10n.locationTrackTripWalking,
                    ),
                    HighlightMiniTag(
                      icon: Icons.directions_bike,
                      label: l10n.locationTrackTripCycling,
                    ),
                    HighlightMiniTag(
                      icon: Icons.directions_car_outlined,
                      label: l10n.locationTrackTripDriving,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _StayAnatomyRow(label: l10n.locationTrackStayLabel),
      ],
    );
  }

  /// The export / import actions and the wire schema.
  Widget _csvPanel(ThemeData theme, AppLocalizations l10n) {
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerHigh : colors.surface,
        borderRadius: AppRadius.small,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(Icons.ios_share, size: 13, color: colors.primary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  l10n.locationTrackExportCsvGz,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.file_download_outlined,
                size: 13,
                color: colors.primary,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  l10n.locationTrackImportMerge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              't,lat,lng · ${trackMergeRecordBytes}B/fix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeSpecimenPill extends StatelessWidget {
  const _RangeSpecimenPill({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
    );
  }
}

class _StayAnatomyRow extends StatelessWidget {
  const _StayAnatomyRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.place_outlined,
            size: 12,
            color: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _VerticalDottedPainter extends CustomPainter {
  const _VerticalDottedPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double y = 3; y < size.height - 2; y += 6) {
      canvas.drawCircle(Offset(size.width / 2, y), 1.4, p);
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDottedPainter oldDelegate) =>
      oldDelegate.color != color;
}
