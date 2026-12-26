/// The movement-track layer's sheet: Google-Maps-Timeline-style day navigator,
/// summary metrics, interactive chronological stays & trips rail, and — always
/// in the resting peek, never behind a drag — the fact that the history exists
/// only on this phone.
library;

import 'dart:async';
import 'dart:io';

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/track/track_timeline.dart';
import 'package:dpip/core/geo/track/track_timeline_entry.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/location_track/location_track_layer.dart';
import 'package:dpip/features/map/presentation/location_track/location_track_state.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:dpip/shared/widgets/day_header.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:dpip/shared/widgets/selectable_pill.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Collapsible sheet on the same peek / rest / full skeleton as the station,
/// tsunami and mesh sheets — except that its peek is measured, not declared.
///
/// The other sheets' peeks are a grip and a line, and a fixed fraction of the
/// screen fits that on any phone. This one has to show the local-only notice
/// at rest, and the shell draws its navigation bar *over* the bottom of the map
/// (`extendBody`): a fraction that clears the bar on a tall phone leaves the
/// notice behind it on a short one, or at a larger text size, or in a language
/// that wraps to three lines. So the sheet lays the peek block out, measures
/// it, and rests exactly that high above the bar.
class LocationTrackSheet extends StatefulWidget {
  const LocationTrackSheet({super.key, required this.layer});

  final LocationTrackMapLayer layer;

  /// The peek before the first measurement — and what the scaffold frames
  /// around until then.
  static const double fallbackPeekExtent = 0.34;

  /// Bounds on the measured peek, so a pathological measurement (a zero-height
  /// first layout, an enormous text scale) still leaves a sheet and a map.
  static const double _minPeek = 0.15;
  static const double _maxPeek = 0.72;

  static const double _expanded = 1;

  @override
  State<LocationTrackSheet> createState() => _LocationTrackSheetState();
}

class _LocationTrackSheetState extends State<LocationTrackSheet> {
  late double _peek = widget.layer.peekExtent;
  late final ValueNotifier<double> _extent = ValueNotifier(_peek);

  /// The map's height at the last layout — what the measured block is a
  /// fraction of.
  double _height = 0;

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  /// [SheetGrip]'s bar plus its margins. Outside the measured block because
  /// the grip hides when the sheet reaches the top — measuring it would change
  /// the peek mid-drag and remount the sheet under the finger.
  static const double _gripHeight = 4 + AppSpacing.sm * 2;

  /// The peek block laid out at [blockHeight]: rest the sheet so all of it
  /// clears the navigation bar.
  ///
  /// Only while resting at the peek. Re-measuring a dragged-open sheet would
  /// remount it, and snap it shut, because its content changed underneath —
  /// pills appearing after the first read, say.
  void _onPeekMeasured(double blockHeight) {
    if (!mounted || _height <= 0) return;
    if ((_extent.value - _peek).abs() > 0.02) return;
    final covered = MediaQuery.paddingOf(context).bottom;
    final next = ((_gripHeight + blockHeight + covered) / _height).clamp(
      LocationTrackSheet._minPeek,
      LocationTrackSheet._maxPeek,
    );
    // A pixel or two of drift is not worth remounting the sheet for.
    if ((next - _peek).abs() < 0.01) return;
    widget.layer.peekExtent = next;
    setState(() => _peek = next);
    // The remount below starts the sheet at the new peek; the chrome only
    // hears about the extent after a drag, so seed it.
    _extent.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final layer = widget.layer;
    final topInset = MediaQuery.paddingOf(context).top;
    final rest = (_peek + 0.3).clamp(_peek, LocationTrackSheet._expanded);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The sheet fills the map, so its constraints are the map's own size —
        // what the camera fit needs, rather than the screen's.
        final viewport = constraints.biggest;
        _height = viewport.height.isFinite ? viewport.height : 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !viewport.isFinite) return;
          layer.rememberFrameMetrics(
            viewport: viewport,
            topInset: topInset,
            bottomInset: viewport.height * _peek,
          );
        });
        return ExtentSheetChrome(
          extent: _extent,
          // Keyed on the peek so a new measurement remounts the sheet at it.
          keyValue: '${LocationTrackMapLayer.layerId}-$_peek',
          initial: _peek,
          min: _peek,
          max: LocationTrackSheet._expanded,
          snapSizes: [if (rest < LocationTrackSheet._expanded) rest],
          content: (context, scrollController) =>
              ValueListenableBuilder<LocationTrackSnapshot?>(
                valueListenable: layer.snapshot,
                builder: (context, snapshot, _) => ListView(
                  controller: scrollController,
                  padding: EdgeInsets.only(
                    bottom:
                        MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
                  ),
                  children: [
                    SheetGrip(extent: _extent),
                    _Measured(
                      onHeight: _onPeekMeasured,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(layer: layer, snapshot: snapshot),
                          // Kept while loading too, so the peek does not jump
                          // when the first read lands.
                          if (snapshot?.recorded ?? true) ...[
                            _RangePicker(layer: layer),
                            _DateNavigator(layer: layer, snapshot: snapshot),
                          ],
                          const _LocalOnlyNotice(),
                        ],
                      ),
                    ),
                    ...switch (snapshot) {
                      null => const [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.xl,
                          ),
                          child: LoadingView(),
                        ),
                      ],
                      LocationTrackSnapshot(recorded: false) => const [
                        _NothingRecorded(),
                      ],
                      final recorded => [
                        if (!recorded.digest.isEmpty)
                          _SummaryStrip(timeline: recorded.timeline),
                        _TimelineSection(layer: layer, snapshot: recorded),
                      ],
                    },
                  ],
                ),
              ),
        );
      },
    );
  }
}

/// Reports [child]'s laid-out height after every build.
class _Measured extends StatelessWidget {
  const _Measured({required this.onHeight, required this.child});

  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize) onHeight(box.size.height);
    });
    return child;
  }
}

/// Title badge, live point count / spinner, and quick fit-to-track button.
class _Header extends StatelessWidget {
  const _Header({required this.layer, required this.snapshot});

  final LocationTrackMapLayer layer;
  final LocationTrackSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final snapshot = this.snapshot;
    final hasTrack =
        snapshot != null && snapshot.recorded && !snapshot.digest.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: AppRadius.small,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.timeline,
              size: 18,
              color: colors.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            l10n.mapLayerLocationTrack,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ValueListenableBuilder<bool>(
              valueListenable: layer.busy,
              builder: (context, busy, _) {
                if (busy) {
                  return const Align(
                    alignment: Alignment.centerRight,
                    child: InlineLoading(size: 16),
                  );
                }
                if (snapshot == null || !snapshot.recorded) {
                  return const SizedBox.shrink();
                }
                final fixes = snapshot.digest.fixes;
                return Text(
                  fixes == 0
                      ? l10n.locationTrackRangeEmpty
                      : l10n.locationTrackRangePoints(
                          formatTrackCount(context, fixes),
                        ),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
              },
            ),
          ),
          if (snapshot != null && snapshot.recorded)
            ListenableBuilder(
              listenable: Listenable.merge([layer.range, layer.selectedDay]),
              builder: (context, _) {
                if (layer.isSingleDay) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: IconButton(
                    onPressed: () =>
                        _openTrackDatePicker(context, layer, snapshot),
                    tooltip: l10n.locationTrackPickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(32, 32),
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                );
              },
            ),
          if (hasTrack) ...[
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              onPressed: layer.recenter,
              tooltip: l10n.locationTrackRecenter,
              icon: const Icon(Icons.fit_screen_outlined, size: 20),
              style: IconButton.styleFrom(
                minimumSize: const Size(32, 32),
                padding: const EdgeInsets.all(AppSpacing.xs),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
          const SizedBox(width: AppSpacing.xs),
          _TrackOverflowMenu(layer: layer, snapshot: snapshot),
        ],
      ),
    );
  }
}

enum _TrackMenuAction { exportCsvGz, importMerge }

class _TrackOverflowMenu extends StatelessWidget {
  const _TrackOverflowMenu({required this.layer, required this.snapshot});

  final LocationTrackMapLayer layer;
  final LocationTrackSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canExport =
        snapshot != null && snapshot!.recorded && snapshot!.fixes > 0;
    return ValueListenableBuilder<bool>(
      valueListenable: layer.busy,
      builder: (context, busy, _) => PopupMenuButton<_TrackMenuAction>(
        enabled: !busy,
        tooltip: l10n.locationTrackMoreActions,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 180),
        icon: const Icon(Icons.more_vert, size: 20),
        style: IconButton.styleFrom(
          minimumSize: const Size(32, 32),
          padding: const EdgeInsets.all(AppSpacing.xs),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onSelected: (action) => switch (action) {
          _TrackMenuAction.exportCsvGz => unawaited(_export(context)),
          _TrackMenuAction.importMerge => unawaited(_import(context)),
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _TrackMenuAction.exportCsvGz,
            enabled: canExport,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.file_upload_outlined, size: 20),
              title: Text(l10n.locationTrackExportCsvGz),
            ),
          ),
          PopupMenuItem(
            value: _TrackMenuAction.importMerge,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.file_download_outlined, size: 20),
              title: Text(l10n.locationTrackImportMerge),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final origin = _shareOrigin(context);
    Directory? tempDir;
    try {
      final cache = await getTemporaryDirectory();
      tempDir = await cache.createTemp('dpip-track-export-');
      final exported = await layer.exportTrackCsvGzTo(tempDir);
      if (exported == null) {
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(l10n.locationTrackExportFailed)),
          );
        return;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(exported.path, mimeType: 'application/gzip')],
          sharePositionOrigin: origin,
        ),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location track share csv.gz');
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.locationTrackExportFailed)));
    } finally {
      if (tempDir != null) {
        try {
          await tempDir.delete(recursive: true);
        } on FileSystemException catch (error) {
          Log.warning('Could not remove temporary track export: $error');
        }
      }
    }
  }

  Future<void> _import(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final locale = Localizations.localeOf(context);
    final pickedPath = await layer.pickTrackFile();
    if (pickedPath == null) return;
    final outcome = await layer.importTrackFile(pickedPath);
    // Do not gate the snackbar on `context.mounted`: importing the first track
    // on an empty device changes the sheet's measured peek height, which
    // remounts the sheet while `ScaffoldMessenger` above it stays alive.
    final message = switch (outcome) {
      TrackImportMerged(:final added, :final total) =>
        l10n.locationTrackImportMerged(
          _formatTrackCountForLocale(locale, added),
          _formatTrackCountForLocale(locale, total),
        ),
      TrackImportEmpty() => l10n.locationTrackImportEmpty,
      TrackImportFailed() => l10n.locationTrackImportFailed,
    };
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static Rect? _shareOrigin(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

/// Google-Maps-Timeline-style `<  Date  >` navigation bar with calendar picker.
///
/// Only visible in single-day mode (`今天` or a picked historical date) so it
/// never competes visually with multi-day spans (`7 天` / `30 天` / `全部`).
class _DateNavigator extends StatelessWidget {
  const _DateNavigator({required this.layer, required this.snapshot});

  final LocationTrackMapLayer layer;
  final LocationTrackSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = intlDateLocale(Localizations.localeOf(context));

    return ListenableBuilder(
      listenable: Listenable.merge([layer.selectedDay, layer.range]),
      builder: (context, _) {
        if (!layer.isSingleDay) return const SizedBox.shrink();
        final today = layer.todayTaipei;
        final active = layer.activeDay;
        final canStepForward = active.isBefore(today);
        final oldest = snapshot?.oldest;
        final firstDay = oldest == null
            ? DateTime(today.year - 5, today.month, today.day)
            : taipeiCalendarDay(oldest);
        final canStepBack = !active.isBefore(
          firstDay.add(const Duration(days: 1)),
        );

        final label = dayHeaderLabel(
          active,
          todayTaipei: today,
          l10n: l10n,
          locale: locale,
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: AppRadius.medium,
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: canStepBack
                      ? () => unawaited(layer.stepDay(-1))
                      : null,
                  tooltip: l10n.locationTrackPrevDay,
                  icon: const Icon(Icons.chevron_left),
                  visualDensity: VisualDensity.compact,
                ),
                Expanded(
                  child: Tooltip(
                    message: l10n.locationTrackPickDate,
                    child: InkWell(
                      borderRadius: AppRadius.small,
                      onTap: () =>
                          _openTrackDatePicker(context, layer, snapshot),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 15,
                              color: colors.primary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Icon(
                              Icons.arrow_drop_down,
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: canStepForward
                      ? () => unawaited(layer.stepDay(1))
                      : null,
                  tooltip: l10n.locationTrackNextDay,
                  icon: const Icon(Icons.chevron_right),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> _openTrackDatePicker(
  BuildContext context,
  LocationTrackMapLayer layer,
  LocationTrackSnapshot? snapshot,
) async {
  final today = layer.todayTaipei;
  final oldest = snapshot?.oldest;
  final rawFirst = oldest == null
      ? DateTime(today.year - 5, today.month, today.day)
      : taipeiCalendarDay(oldest);
  final boundedFirst = rawFirst.isAfter(today) ? today : rawFirst;
  final active = layer.activeDay;
  final initial = active.isBefore(boundedFirst)
      ? boundedFirst
      : active.isAfter(today)
      ? today
      : active;
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: boundedFirst,
    lastDate: today,
    currentDate: today,
  );
  if (picked == null || !context.mounted) return;
  unawaited(layer.selectDay(picked));
}

/// 今天 / 7 天 / 30 天 / 全部.
class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.layer});

  final LocationTrackMapLayer layer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([layer.range, layer.selectedDay]),
      builder: (context, _) {
        final selected = layer.range.value;
        final isCustomDay = layer.selectedDay.value != null;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final range in TrackRange.values)
                SelectablePill(
                  label: switch (range) {
                    TrackRange.today => l10n.locationTrackRangeToday,
                    TrackRange.week => l10n.locationTrackRangeWeek,
                    TrackRange.month => l10n.locationTrackRangeMonth,
                    TrackRange.all => l10n.locationTrackRangeAll,
                  },
                  selected: !isCustomDay && range == selected,
                  onTap: () => unawaited(layer.selectRange(range)),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Where the data lives, and what loses it.
///
/// In the peek, above everything that needs a drag, and present in every state
/// — empty, loading, recorded. A movement history is the most personal thing
/// the app holds; whether it leaves the phone is not a detail to find on page
/// two, and "uninstalling deletes it" is something to know before relying on
/// it, not after.
class _LocalOnlyNotice extends StatelessWidget {
  const _LocalOnlyNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.32),
          borderRadius: AppRadius.small,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs + 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.phonelink_lock_outlined,
                  size: 16,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).locationTrackLocalOnly,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three-column Google Maps Timeline summary strip: Distance · Places · Moving.
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.timeline});

  final TrackTimeline timeline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dividerColor = colors.outlineVariant.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: AppRadius.medium,
          border: Border.all(color: dividerColor),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    icon: Icons.straighten_outlined,
                    value: formatTrackDistance(timeline.totalDistanceKm),
                    label: l10n.locationTrackMetricDistance,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.place_outlined,
                    value: formatTrackCount(context, timeline.stayCount),
                    label: l10n.locationTrackMetricPlaces,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.schedule_outlined,
                    value: formatTrackDuration(
                      l10n,
                      timeline.totalMovingDuration,
                    ),
                    label: l10n.locationTrackMetricMoving,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: colors.primary),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chronological Google-Maps-Timeline-style feed of stays and trips.
class _TimelineSection extends StatelessWidget {
  const _TimelineSection({required this.layer, required this.snapshot});

  final LocationTrackMapLayer layer;
  final LocationTrackSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final entries = snapshot.timeline.entries;

    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: AppRadius.medium,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                Icon(
                  Icons.event_busy_outlined,
                  size: 32,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.locationTrackRangeEmpty,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (layer.isSingleDay) ...[
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () =>
                        unawaited(layer.selectRange(TrackRange.week)),
                    child: Text(l10n.locationTrackDayEmptyAction),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final grouped = _groupEntriesByDay(entries);
    final showDayHeaders = !layer.isSingleDay || grouped.length > 1;

    return ValueListenableBuilder<String?>(
      valueListenable: layer.selectedEntryId,
      builder: (context, selectedId, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.locationTrackTimelineSection),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var g = 0; g < grouped.length; g++) ...[
                  if (showDayHeaders)
                    Padding(
                      padding: EdgeInsets.only(top: g == 0 ? 0 : AppSpacing.md),
                      child: InkWell(
                        borderRadius: AppRadius.small,
                        onTap: () => unawaited(layer.selectDay(grouped[g].day)),
                        child: DayHeader(
                          day: grouped[g].day,
                          count: grouped[g].entries.length,
                        ),
                      ),
                    ),
                  for (var i = 0; i < grouped[g].entries.length; i++)
                    switch (grouped[g].entries[i]) {
                      TrackStayEntry(:final stay) => _StayRow(
                        layer: layer,
                        stay: stay,
                        selected: selectedId == stay.id,
                        isFirst: i == 0,
                        isLast: i == grouped[g].entries.length - 1,
                        onTap: () => layer.selectEntry(TrackStayEntry(stay)),
                      ),
                      TrackTripEntry(:final trip) => _TripRow(
                        trip: trip,
                        selected: selectedId == trip.id,
                        isFirst: i == 0,
                        isLast: i == grouped[g].entries.length - 1,
                        onTap: () => layer.selectEntry(TrackTripEntry(trip)),
                      ),
                    },
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Groups chronological [entries] by Taipei day. Days are ordered newest
  /// first so multi-day windows lead with recent outings, while entries inside
  /// each day stay chronological top-to-bottom like Google Maps Timeline.
  static List<({DateTime day, List<TrackTimelineEntry> entries})>
  _groupEntriesByDay(List<TrackTimelineEntry> entries) {
    final map = <DateTime, List<TrackTimelineEntry>>{};
    for (final entry in entries) {
      final day = taipeiCalendarDay(entry.startTime);
      map.putIfAbsent(day, () => []).add(entry);
    }
    final days = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final day in days) (day: day, entries: map[day]!)];
  }
}

/// One visited place card on the timeline rail.
class _StayRow extends StatelessWidget {
  const _StayRow({
    required this.layer,
    required this.stay,
    required this.selected,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final LocationTrackMapLayer layer;
  final TrackStay stay;
  final bool selected;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  static const double _railWidth = 36;
  static const double _badgeSize = 28;
  static const double _cardTopPad = AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final placeName = layer.resolvePlaceName(stay.latitude, stay.longitude);
    final title = placeName ?? l10n.locationTrackStayLabel;
    final startClock = _formatClock(stay.startTime);
    final endClock = _formatClock(stay.endTime);
    final duration = stay.duration;
    final timeSpan = duration.inMinutes >= 1
        ? '$startClock – $endClock'
        : startClock;
    final subtitle = duration.inMinutes >= 1
        ? '$timeSpan · ${l10n.locationTrackStayDuration(formatTrackDuration(l10n, duration))}'
        : timeSpan;

    return Stack(
      children: [
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: _railWidth,
          child: _SolidRail(
            stub: _cardTopPad + AppSpacing.md + _badgeSize / 2,
            isFirst: isFirst,
            isLast: isLast,
            color: colors.primary.withValues(alpha: 0.35),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(
            top: _cardTopPad,
            bottom: AppSpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _railWidth,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Center(
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      width: _badgeSize,
                      height: _badgeSize,
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primary
                            : colors.primaryContainer,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? colors.primary
                              : colors.primary.withValues(alpha: 0.4),
                          width: selected ? 2 : 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        selected ? Icons.place : Icons.place_outlined,
                        size: 16,
                        color: selected
                            ? colors.onPrimary
                            : colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: AppRadius.medium,
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primaryContainer.withValues(alpha: 0.42)
                            : colors.surfaceContainerLow,
                        borderRadius: AppRadius.medium,
                        border: Border.all(
                          color: selected
                              ? colors.primary
                              : colors.outlineVariant.withValues(alpha: 0.45),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (placeName == null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '${stay.latitude.toStringAsFixed(4)}, '
                                    '${stay.longitude.toStringAsFixed(4)}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant.withValues(
                                        alpha: 0.75,
                                      ),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Icon(
                            selected ? Icons.my_location : Icons.chevron_right,
                            size: 18,
                            color: selected
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One movement connector between two stays, with Google Maps' signature
/// dotted vertical path rail.
class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.selected,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final TrackTrip trip;
  final bool selected;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  static const double _railWidth = _StayRow._railWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final (icon, modeLabel) = switch (trip.mode) {
      TrackTravelMode.walking => (
        Icons.directions_walk,
        l10n.locationTrackTripWalking,
      ),
      TrackTravelMode.cycling => (
        Icons.directions_bike,
        l10n.locationTrackTripCycling,
      ),
      TrackTravelMode.driving => (
        Icons.directions_car_outlined,
        l10n.locationTrackTripDriving,
      ),
    };
    final distance = formatTrackDistance(trip.distanceKm);
    final duration = formatTrackDuration(l10n, trip.duration);
    final clockRange =
        '${_formatClock(trip.startTime)} – ${_formatClock(trip.endTime)}';

    return Stack(
      children: [
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: _railWidth,
          child: CustomPaint(
            painter: _DottedRailPainter(
              color: selected
                  ? colors.primary
                  : colors.primary.withValues(alpha: 0.55),
              dotRadius: selected ? 2.6 : 2.0,
              trimTop: isFirst,
              trimBottom: isLast,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              const SizedBox(width: _railWidth + AppSpacing.sm),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: AppRadius.small,
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primaryContainer.withValues(alpha: 0.38)
                            : Colors.transparent,
                        borderRadius: AppRadius.small,
                        border: Border.all(
                          color: selected ? colors.primary : Colors.transparent,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs + 2,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            icon,
                            size: 16,
                            color: selected
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$modeLabel · $distance · $duration',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: selected
                                        ? colors.onPrimaryContainer
                                        : colors.onSurface,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  clockRange,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SolidRail extends StatelessWidget {
  const _SolidRail({
    required this.stub,
    required this.isFirst,
    required this.isLast,
    required this.color,
  });

  final double stub;
  final bool isFirst;
  final bool isLast;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 2,
        height: stub,
        color: isFirst ? Colors.transparent : color,
      ),
      Expanded(
        child: Container(width: 2, color: isLast ? Colors.transparent : color),
      ),
    ],
  );
}

class _DottedRailPainter extends CustomPainter {
  const _DottedRailPainter({
    required this.color,
    required this.dotRadius,
    required this.trimTop,
    required this.trimBottom,
  });

  final Color color;
  final double dotRadius;
  final bool trimTop;
  final bool trimBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final cx = size.width / 2;
    final startY = trimTop ? size.height * 0.25 : 4.0;
    final endY = trimBottom ? size.height * 0.75 : size.height - 4.0;
    const step = 8.0;
    for (var y = startY; y <= endY; y += step) {
      canvas.drawCircle(Offset(cx, y), dotRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DottedRailPainter old) =>
      old.color != color ||
      old.dotRadius != dotRadius ||
      old.trimTop != trimTop ||
      old.trimBottom != trimBottom;
}

/// Nothing has been recorded: say how recording starts, and offer the way
/// there. Recording itself has no switch — it follows the background-location
/// grant.
class _NothingRecorded extends StatelessWidget {
  const _NothingRecorded();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          EmptyView(
            icon: Icons.route_outlined,
            message: l10n.locationTrackEmpty,
          ),
          Text(
            l10n.locationTrackEmptyBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.tonalIcon(
            onPressed: () => context.pushNamed(AppRoutes.permissions),
            icon: const Icon(Icons.verified_user_outlined),
            label: Text(l10n.permissionsTitle),
          ),
        ],
      ),
    );
  }
}

String _formatClock(DateTime utc) {
  final wall = AppTime.taipei(utc);
  final h = wall.hour.toString().padLeft(2, '0');
  final m = wall.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Formats a distance in km as `850 m`, `3.4 km`, or `128 km`.
String formatTrackDistance(double km) {
  if (km < 1.0) {
    return '${(km * 1000).round()} m';
  }
  if (km < 100.0) {
    return '${km.toStringAsFixed(1)} km';
  }
  return '${km.round()} km';
}

/// Formats a duration compactly using localized units.
String formatTrackDuration(AppLocalizations l10n, Duration duration) {
  final totalMinutes = duration.inMinutes;
  if (totalMinutes <= 0) return l10n.locationTrackDurationUnderMinute;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return l10n.locationTrackDurationMinutes(minutes);
  if (minutes == 0) return l10n.locationTrackDurationHours(hours);
  return l10n.locationTrackDurationHoursMinutes(hours, minutes);
}

/// [count] with the reader's digit grouping (`1,234` / `1.234`).
///
/// `intl` has number data for fewer locales than the app ships, and asking it
/// for one it lacks throws instead of falling back — so the full tag, then the
/// language, then English.
String formatTrackCount(BuildContext context, int count) =>
    _formatTrackCountForLocale(Localizations.localeOf(context), count);

String _formatTrackCountForLocale(Locale locale, int count) {
  final tag = locale.toString();
  final resolved = NumberFormat.localeExists(tag)
      ? tag
      : NumberFormat.localeExists(locale.languageCode)
      ? locale.languageCode
      : 'en';
  return NumberFormat.decimalPattern(resolved).format(count);
}
