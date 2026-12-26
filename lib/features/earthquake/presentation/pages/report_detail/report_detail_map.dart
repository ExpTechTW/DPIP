import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report_snapshot.dart';
import 'package:dpip/features/earthquake/domain/report/report_repository.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_detail_sheet.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_map_features.dart';
import 'package:dpip/features/earthquake/presentation/pages/report_detail/report_share_button.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_sheet.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_basemap.dart';
import 'package:dpip/features/earthquake/replay_eew_probe.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/map_compass.dart';
import 'package:dpip/shared/map/base/map_image_density.dart';
import 'package:dpip/shared/map/base/map_town_labels.dart';
import 'package:dpip/shared/map/layers/gsi/gsi_overlay_controller.dart';
import 'package:dpip/shared/seismic/intensity_icon_renderer.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The map surface: epicentre + per-town intensity dots, framed to the
/// report's extent, with [ReportDetailSheet] docked at the bottom.
class ReportDetailMap extends StatefulWidget {
  const ReportDetailMap({
    super.key,
    required this.report,
    required this.source,
    required this.sheetExpanded,
    required this.imageSaver,
  });

  final EarthquakeReport report;
  final Result<CoreEarthquakeReportSnapshot> source;

  /// Hands [ReportDetailPage.imageSaver] down to the sheet's report-image card
  /// — the widget that owns the save button.
  final ImageSaver imageSaver;

  /// Set by [ReportDetailSheet] as it's dragged — drives the page's floating
  /// back button's visibility (see [ReportDetailPage]).
  final ValueNotifier<bool> sheetExpanded;

  @override
  State<ReportDetailMap> createState() => _ReportDetailMapState();
}

class _ReportDetailMapState extends State<ReportDetailMap> with ReportBasemap {
  static const String _sourceId = 'report-detail-src';
  static const String _symbolLayerId = 'report-detail-symbol';

  /// Icon size by zoom — far past the legacy app's `kSymbolIconSize` (5 →
  /// 0.2, 15 → 0.6): those source PNGs render at native (device-pixel) size,
  /// so on a modern 3x display that old scale is only ~20 logical px — this
  /// page needs the marker legible at a glance, so it's sized up accordingly.
  ///
  /// [intensityIconSizeCurve] also folds in [mapIconDensityFactor] to account
  /// for the image density recorded by each platform. Android bitmap density
  /// can follow the display density, so a fixed 1/3 factor can shrink markers
  /// twice on dense screens.
  List<Object> get _iconSizeExpression => intensityIconSizeCurve(
    mapIconDensityFactor(
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    ),
  );

  /// Whether the replay archive still holds this report's moment.
  ///
  /// Probed once on every visit rather than compared against a fixed date:
  /// the archive's retained window moves as data is added and pruned. A 404
  /// hides the chip; the check ends there, no polling.
  bool _replayAvailable = false;

  @override
  void initState() {
    super.initState();
    unawaited(_probeReplay());
  }

  /// One request per page visit: the archive answers 404 once the report is
  /// older than what it still keeps, and that window is not fixed. A probe
  /// that fails for any other reason keeps the chip — a timeout does not mean
  /// the event was never replayable.
  Future<void> _probeReplay() async {
    final repository = context.read<ReportRepository>();
    final timestamp =
        widget.report.originTimeUtc.millisecondsSinceEpoch -
        replayLeadIn.inMilliseconds;
    final result = await repository.hasReplayAt(timestamp);
    if (!mounted) return;
    setState(() {
      _replayAvailable = switch (result) {
        Ok(:final value) => value,
        Err() => true,
      };
    });
  }

  Future<void> _onStyleLoaded() async {
    final controller = mapController;
    if (controller == null) return;
    styleLoaded = true;
    final dark = Theme.of(context).brightness == Brightness.dark;
    try {
      await _loadIcons(controller);
      await controller.addSource(
        _sourceId,
        GeojsonSourceProperties(
          data: reportMarkersGeoJson(widget.report, dark: dark),
        ),
      );
      await controller.addSymbolLayer(
        _sourceId,
        _symbolLayerId,
        SymbolLayerProperties(
          iconImage: const ['get', 'icon'],
          iconSize: _iconSizeExpression,
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
          symbolZOrder: 'source',
        ),
      );
    } catch (e, st) {
      Log.handle(e, st, 'report detail map render failed');
    }
    reassertBasemap();
    _frame();
  }

  /// Registers cached marker PNGs because a style reload discards its images.
  Future<void> _loadIcons(MapLibreMapController controller) async {
    final icons = await IntensityIconRenderer.renderAll();
    for (final entry in icons.entries) {
      await controller.addImage(entry.key, entry.value);
    }
  }

  /// Fits the camera once, leaving room for the sheet at its resting height —
  /// not re-run on drag (the sheet's resting fraction is a fixed chrome
  /// allowance, matching [MapScaffold]'s per-layer `bottomChromeFraction`).
  void _frame() => frameBounds(
    reportBounds(widget.report),
    bottomInset: (viewport) => viewport.height * ReportDetailSheet.rest,
  );

  void _openShare() {
    final report = widget.report;
    final source = widget.source;
    unawaited(
      EarthquakeShareSheet(
        report: report,
        source: source,
        saver: widget.imageSaver,
        isReportCurrent: () =>
            mounted &&
            widget.report == report &&
            identical(widget.source, source),
      ).show(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GsiOverlayScope(
      controller: gsi,
      child: Stack(
        children: [
          Positioned.fill(
            child: BaseMap(
              showUserLocation: false,
              compassEnabled: false,
              includeTerrainInStyle: !initialOsmEnabled,
              onMapCreated: onMapCreated,
              onStyleLoaded: () => unawaited(_onStyleLoaded()),
              onCameraMove: (position) => bearing.value = position.bearing,
            ),
          ),
          Positioned.fill(
            child: ReportDetailSheet(
              report: widget.report,
              expandedNotifier: widget.sheetExpanded,
              saver: widget.imageSaver,
              replayAvailable: _replayAvailable,
              onShare: _openShare,
            ),
          ),
          // Base-map options (OSM detailed map / terrain relief / township
          // names) above the compass — the same chrome the 強震監視器 carries in
          // the map tab, persisted to the shared settings store. Above the
          // sheet so a dragged-up sheet can never hide the controls — but like
          // the floating back button top-left, both disappear once the sheet
          // is fully expanded, leaving the reading surface unobstructed.
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ValueListenableBuilder<bool>(
                  valueListenable: widget.sheetExpanded,
                  builder: (context, expanded, child) =>
                      expanded ? const SizedBox.shrink() : child!,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ReportShareButton(onTap: _openShare),
                          const SizedBox(width: AppSpacing.sm),
                          MapBasemapMenu(
                            showTownLabels: showTownLabels,
                            onShowTownLabelsChanged: setShowTownLabels,
                            showTerrain: showTerrain,
                            onShowTerrainChanged: setShowTerrain,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      MapCompass(bearing: bearing, onPressed: resetNorth),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
