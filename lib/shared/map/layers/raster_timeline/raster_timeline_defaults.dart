/// What a raster timeline layer may tune, each with its default, and the parts
/// of the map-layer contract that no raster timeline varies.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/map/base/map_style.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// The overridable values of a `RasterTimelineLayer`. Holds no state: the frame
/// bookkeeping that reads them lives in the layer.
abstract class RasterTimelineDefaults implements MapLayer {
  @override
  MapPalette? get lightMapPalette => null;

  /// Opacity of the frame currently under the scrubber.
  @protected
  double get opacity;

  /// How many frames either side of the current one are kept **mounted and
  /// drawn** (transparent), so they can load before a scrub reaches them.
  ///
  /// Each extra frame costs a raster draw call every rendered frame plus a
  /// viewport of loaded tiles, so this stays small — [warmRadius] is the cheap
  /// way to widen the range a drag handles smoothly.
  @protected
  int get ringRadius => 2;

  /// How many frames either side have their tiles pushed into MapLibre's
  /// memory ahead of demand.
  ///
  /// This is the preferred window for a local-only warm. It is not a readiness
  /// claim: a URL absent from L2 remains cold, and the exact target probe gates
  /// the later cutover.
  @protected
  int get warmRadius => 4;

  /// Maximum frame candidates considered by one settled fill.
  ///
  /// This was 512, chosen to be wider than the 48 MiB mirror can hold on the
  /// reasoning that the fill stops at 90% of the native cap anyway. A device
  /// trace showed why that reasoning does not survive contact: 512 candidates
  /// is 12,288 tile URLs, whose **L1 presence probe alone cost 635 ms** — 32
  /// platform messages — before a single byte was read, and the fill that
  /// followed took 2.7 s and was superseded after scanning 3,456 of them. The
  /// budget was never the mirror; it was the probe, and it was being paid in
  /// full on every camera idle for a fill that rarely finished.
  ///
  /// 128 keeps a band several times wider than a fast drag can cross, costs a
  /// quarter of the probe, and — being ~8 MiB of bodies — completes well inside
  /// the mirror instead of racing it. A band that finishes is worth more than a
  /// wider one that is cancelled. Near a series edge the unused side is given
  /// to the other side instead of wasting half the budget.
  @protected
  int get warmFrameBudget => 128;

  /// Mounted-source ceiling. This is deliberately much smaller than
  /// [warmFrameBudget]: L1 holds compressed response bodies, while a mounted
  /// MapLibre raster source can retain a decoded 512 px texture for every tile
  /// in the viewport. Keeping 32 frames mounted pushed an iOS simulator above
  /// 800 MiB even though the byte cache itself was capped at 48 MiB.
  ///
  /// Five slots are the visible +/-[ringRadius] ring; seven more are decoded
  /// ahead through the bounded idle worker pool. Eight made even an ordinary
  /// two-hour radar preview cross the expensive source-mount path repeatedly;
  /// twelve keeps that common GIF-like gesture local while remaining far below
  /// the old 32-source / 800 MiB failure mode. Frames outside this window still
  /// come from the much wider L1 fill, so mounting one during a scrub is local
  /// without retaining a whole timeline of decoded textures.
  /// Beyond this ceiling the least-recently-shown source is removed outright —
  /// `visibility: none` alone does not release its native tile textures.
  @protected
  int get maxResident => 12;

  /// Where this layer's frames are anchored in the style.
  ///
  /// Defaults to under the base style's county borders, which keeps them legible
  /// through the raster. A layer that supplies its **own** borders on top should
  /// return null instead: leaving the base ones showing through as well draws
  /// every boundary twice, at two weights, and the pair reads as a smear.
  @protected
  String? get rasterBelowLayerId => outlineLayerId;

  /// The seam between this layer's frames and the chrome drawn over them.
  ///
  /// Every frame mounts **below** this layer and every piece of chrome mounts
  /// **above** it, which is the only thing that keeps the two apart while the
  /// timeline is being scrubbed. `belowLayerId` inserts *immediately* below its
  /// anchor, so when the frames and the borders shared one anchor
  /// ([rasterBelowLayerId]) each newly-mounted frame landed on top of the
  /// borders that were added at attach — the county and township lines sank
  /// under the echo the moment the user dragged the timeline, and stayed there.
  ///
  /// It is an empty GeoJSON line layer: it draws nothing and costs nothing, it
  /// exists only to hold a position in the style's layer order.
  String get frameSeamLayerId => '$id-frame-seam';

  /// Where chrome drawn *over* the frames anchors — above [frameSeamLayerId],
  /// under the same style layer the frames are held beneath.
  ///
  /// Chrome must not pick its own anchor: one that resolves below the seam puts
  /// the overlay under the raster it is supposed to annotate, which is how the
  /// radar scan-range circle came to be drawn beneath the echo.
  @protected
  String? get chromeBelowLayerId => rasterBelowLayerId;

  /// What the frame times *are*, for the timeline caption above the date.
  ///
  /// Observed data (radar, satellite) keeps the shared "observed" label; a
  /// forecast layer says so instead, so its frames are never read as
  /// measurements.
  String timelineCaption(BuildContext context) =>
      AppLocalizations.of(context).mapTimelineObserved;

  /// How long one frame's data represents, when a frame is a period rather
  /// than a point — `null` keeps the shared point-in-time timeline label.
  ///
  /// A next-hour forecast's frame at 21:00 estimates the 21:00–22:00 window,
  /// so a layer like QPESUMS returns the hour and the timeline renders the
  /// selected frame as a range instead of a bare instant.
  Duration? get framePeriod => null;

  /// Whether [frames] are all one forecast-model run — when true, the oldest
  /// valid frame is that run's issue time (資料時間).
  ///
  /// Observed layers leave this false; a forecast may opt in only when every
  /// returned valid time is guaranteed to come from the same cycle.
  @protected
  bool get framesAreOneRun => false;

  /// Hook for extra style work once this layer's first frame is on the map
  /// (e.g. an outline layer that only makes sense over this overlay).
  @protected
  Future<void> onAttached(MapLibreMapController controller) async {}

  /// Undoes [onAttached]. Called from [clear].
  @protected
  Future<void> onDetached(MapLibreMapController controller) async {}

  // --- MapLayer surface a raster timeline never varies -----------------------

  @override
  bool get usesTimeline => true;

  @override
  String? subtitle(BuildContext context) => null;

  @override
  double get bottomChromeFraction => 0;

  @override
  double get mapMinZoom => 4;

  @override
  double get mapMaxZoom => BaseMap.maxZoom;

  @override
  Future<void> render(MapLibreMapController controller) async {}

  @override
  Future<void> onMapTap(
    LatLng latLng,
    MapLibreMapController controller,
  ) async {}

  @override
  Widget buildSheet(BuildContext context) => const SizedBox.shrink();

  @override
  Widget buildTopTrailingChrome(
    BuildContext context, {
    required ValueListenable<bool> showTownLabels,
    required ValueChanged<bool> onShowTownLabelsChanged,
    required ValueListenable<bool> showTerrain,
    required ValueChanged<bool> onShowTerrainChanged,
    required Future<void> Function() onReloadActive,
  }) => const SizedBox.shrink();

  @override
  Widget buildMapOverlay(BuildContext context) => const SizedBox.shrink();

  @override
  Widget? buildLegendAccessory(BuildContext context) => null;

  @override
  bool get overlayFollowsCamera => true;

  @override
  void onMapGestureStart() {}

  @override
  void onMapGestureEnd() {}
}
