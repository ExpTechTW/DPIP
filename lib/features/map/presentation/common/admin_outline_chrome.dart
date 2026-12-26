/// Switchable administrative borders (縣市 / 鄉鎮) for a weather raster that
/// covers the base style's borders, redrawn **over** the raster.
library;

import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/map_reference_outline_controller.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/admin_outline.dart';
import 'package:dpip/shared/map/layers/raster_timeline_layer.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// The reference admin frame a weather raster can sit over.
///
/// A full-saturation raster (radar echo, QPESUMS forecast, wind forecast)
/// covers the base style's borders exactly where the weather is worth looking
/// at, so the layer draws its own county and township borders **on top** of the
/// raster, each switchable. The two questions are independent — "which county"
/// and "which township" — so they are two toggles, and both ship **on**, because
/// an unidentified county is one you cannot act on.
///
/// The geometry is [AdminOutline]'s shared casing construction for every
/// consumer; only the ids come from the base style's own source, so a map
/// showing two rasters at once draws two independent border sets.
mixin AdminOutlineChrome on RasterTimelineLayer {
  /// The persisted, shared toggle state — one instance for every raster layer
  /// that mixes this in, so a choice made on one layer's menu is already in
  /// effect (and already saved) on every other one, live.
  MapReferenceOutlineController get referenceOutline;

  /// Whether 國界 (world country borders) are redrawn above the raster.
  ///
  /// On by default: the base style's own borders are covered by the raster
  /// everywhere the weather shows, and the world frame is the reference a
  /// reader keeps when the map zooms past a county mesh — so every weather
  /// layer ships with it, and a reader who finds it noise can turn it off.
  bool get showGlobalOutline => referenceOutline.showGlobalOutline;

  /// Whether 縣市 borders are redrawn above the raster.
  bool get showCountyOutline => referenceOutline.showCountyOutline;

  /// Whether 鄉鎮 borders are redrawn above the raster. Separate from the
  /// county toggle: they are different questions ("which city" vs "which
  /// township"), and the finer mesh is the first thing a reader wants gone when
  /// studying a single cell.
  bool get showTownOutline => referenceOutline.showTownOutline;

  /// The live map controller, set on attach and cleared on detach. Shared with
  /// chrome mixins layered above this one, so it is protected rather than
  /// library-private.
  @protected
  MapLibreMapController? controller;
  final Set<AdminBoundary> _boundariesShown = {};

  /// All admin-chrome listenables, for a legend that follows the toggles.
  Listenable get adminChromeListenable => referenceOutline;

  /// Which boundary sets should currently be on the map.
  Set<AdminBoundary> get _wantedBoundaries => {
    // Inserted finest → coarsest so the later, coarser frame wins where two
    // run together along a coastline.
    if (showTownOutline) AdminBoundary.town,
    if (showCountyOutline) AdminBoundary.county,
    if (showGlobalOutline) AdminBoundary.global,
  };

  /// Turns the 國界 borders on/off, applying it to every attached layer
  /// sharing [referenceOutline] immediately.
  void setShowGlobalOutline(bool value) =>
      referenceOutline.setShowGlobalOutline(value);

  /// Turns the 縣市 borders on/off, applying it to every attached layer
  /// sharing [referenceOutline] immediately.
  void setShowCountyOutline(bool value) =>
      referenceOutline.setShowCountyOutline(value);

  /// Turns the 鄉鎮 borders on/off, applying it to every attached layer
  /// sharing [referenceOutline] immediately.
  void setShowTownOutline(bool value) =>
      referenceOutline.setShowTownOutline(value);

  @override
  Future<void> onAttached(MapLibreMapController controller) async {
    super.onAttached(controller);
    this.controller = controller;
    // A shared preference can change from another attached layer's menu, not
    // just this one's — resync whenever it does, for as long as this layer is
    // actually on the map to resync.
    referenceOutline.addListener(_onReferenceOutlineChanged);
    await _syncBoundaries();
  }

  @override
  Future<void> onDetached(MapLibreMapController controller) async {
    super.onDetached(controller);
    referenceOutline.removeListener(_onReferenceOutlineChanged);
    this.controller = null;
    // Only undo what was actually added — tearing down an overlay that was
    // never mounted issues removals the map never asked for.
    for (final boundary in _boundariesShown.toList()) {
      _boundariesShown.remove(boundary);
      await AdminOutline.remove(controller, boundary);
    }
  }

  void _onReferenceOutlineChanged() {
    unawaited(_syncBoundaries());
  }

  @override
  void onStyleReset() {
    // The style reload dropped every runtime layer, these included; forget them
    // so the next attach re-adds instead of no-oping on stale state.
    _boundariesShown.clear();
    super.onStyleReset();
  }

  /// Brings the drawn boundary sets in line with the toggles.
  Future<void> _syncBoundaries() async {
    final controller = this.controller;
    if (controller == null) return;

    final wanted = _wantedBoundaries;
    try {
      for (final boundary in AdminBoundary.values) {
        final shown = _boundariesShown.contains(boundary);
        if (wanted.contains(boundary) == shown) continue;
        if (shown) {
          _boundariesShown.remove(boundary);
          await AdminOutline.remove(controller, boundary);
        } else {
          _boundariesShown.add(boundary);
          await AdminOutline.add(
            controller,
            boundary,
            belowLayerId: chromeBelowLayerId,
          );
        }
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'Failed to sync the admin outlines');
    }
  }

  /// The admin chrome's legend entries, following the toggles — a legend naming
  /// a line that is not on the map is worse than no legend.
  ///
  /// The core stroke's colour arrives already colour-vision corrected from
  /// [AdminOutline.lineColor]'s own definition — converting it to a [Color]
  /// here must not correct it a second time. Only the casing black, declared in
  /// this file, is corrected here.
  List<SymbolLegendItem> adminLegendItems(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      if (showGlobalOutline)
        SymbolLegendItem(
          swatch: LineSwatch(
            color: colorFromHexRgb(AdminOutline.lineColor)!,
            width: AdminBoundary.global.lineWidth,
            opacity: AdminBoundary.global.lineOpacity,
            casingColor: const Color(0xFF000000).vision,
            casingWidth: AdminBoundary.global.casingWidth,
            casingOpacity: AdminBoundary.global.casingOpacity,
          ),
          label: l10n.radarGlobalOutline,
        ),
      if (showCountyOutline)
        SymbolLegendItem(
          swatch: LineSwatch(
            color: colorFromHexRgb(AdminOutline.lineColor)!,
            width: AdminBoundary.county.lineWidth,
            opacity: AdminBoundary.county.lineOpacity,
            casingColor: const Color(0xFF000000).vision,
            casingWidth: AdminBoundary.county.casingWidth,
            casingOpacity: AdminBoundary.county.casingOpacity,
          ),
          label: l10n.radarCountyOutline,
        ),
      if (showTownOutline)
        SymbolLegendItem(
          swatch: LineSwatch(
            color: colorFromHexRgb(AdminOutline.lineColor)!,
            width: AdminBoundary.town.lineWidth,
            opacity: AdminBoundary.town.lineOpacity,
            casingColor: const Color(0xFF000000).vision,
            casingWidth: AdminBoundary.town.casingWidth,
            casingOpacity: AdminBoundary.town.casingOpacity,
          ),
          label: l10n.radarTownOutline,
        ),
    ];
  }

  /// A legend card that follows the admin toggles: the swatches are inserted
  /// under the caller's scale block, joined by a divider.
  Widget adminLegendSection(BuildContext context) {
    final overlays = adminLegendItems(context);
    if (overlays.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Divider(
          height: 1,
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.5),
        ),
        const SizedBox(height: AppSpacing.sm),
        SymbolLegend(items: overlays),
      ],
    );
  }
}
