/// How a raster frame is painted at each point of its life on the map.
library;

import 'package:maplibre_gl/maplibre_gl.dart';

/// The paint values of a timeline's raster frames.
abstract final class RasterFramePaint {
  /// Paint a frame is mounted with.
  ///
  /// The zero transition is what makes a scrub read as a loop rather than a
  /// smear: `raster-opacity` is an animated paint property whose style-spec
  /// default is a **300 ms** cross-fade, so every swap used to blend two frames
  /// for longer than the finger takes to cross the next one — the map could
  /// never catch up, however fast the tiles resolved.
  static RasterLayerProperties mount(double value) => RasterLayerProperties(
    visibility: 'visible',
    rasterOpacity: value,
    // Separate from the opacity transition below: MapLibre also fades each
    // tile in for 300 ms when a source is mounted or a parent tile is
    // replaced. A timeline source that comes back from L1 therefore still
    // flashes transparent even though the cache hit itself takes ~2 ms.
    // Frames are discrete observations, so an in-between tile has no
    // truthful visual meaning; draw the cached/new tile atomically.
    rasterFadeDuration: 0,
    rasterOpacityTransition: instantTransition,
  );

  /// The zero cross-fade every opacity write must carry.
  ///
  /// Declared at mount, `raster-opacity-transition` usually governs later
  /// changes for free — but only while the native layer keeps it. Some paths
  /// (a style reload, the platform's layer re-add, an update that only carries
  /// the changed property) can lose it, which silently restores the 300 ms
  /// style-spec default and ghosts every old frame behind a fast scrub. Sending
  /// it with every write makes the zero fade explicit instead of remembered.
  static const Map<String, Object> instantTransition = {
    'duration': 0,
    'delay': 0,
  };

  /// Scrub-path paint: opacity + its zero transition.
  ///
  /// Sent with `skipNulls` so the platform call carries just these two
  /// properties instead of every raster property the layer type has — the full
  /// form makes the platform side re-assign eight values that did not change,
  /// on a path that runs for every frame the finger crosses.
  static RasterLayerProperties opacity(double value) => RasterLayerProperties(
    rasterOpacity: value,
    rasterOpacityTransition: instantTransition,
  );

  /// What a frame that must *load* while staying unseen is drawn at: the
  /// settle target under the still-opaque previous frame, and an idle-preload
  /// candidate.
  ///
  /// Not zero, and the difference is whether the frame loads at all. MapLibre
  /// Native's `RenderRasterLayer::evaluate` sets the layer's render pass to
  /// *none* when `raster-opacity` is exactly 0; a layer with no pass does not
  /// `needsRendering()`, and the tile pyramid then marks its tiles *optional*
  /// — served from cache if present, never requested. So a "transparent"
  /// mount at 0 preloaded nothing: every cold settle sat out the full
  /// readiness timeout waiting for tiles nobody had asked for, and the idle
  /// preload timed out candidate after candidate the same way.
  ///
  /// One 8-bit level is under what a pixel can show over the opaque current
  /// frame, and it is enough for the renderer to treat the layer as drawn —
  /// which is what makes it fetch.
  ///
  /// The ±`ringRadius` neighbours deliberately stay at **0**: at this value
  /// every one of them would re-fetch and re-decode its viewport on every pan,
  /// five viewports of raster work per gesture on a low-end phone instead of
  /// one. They come from the L2 warm band and the idle preload instead, which
  /// is where their bytes were always coming from.
  static const double preloadOpacity = 1 / 255;

  static const RasterLayerProperties hidden = RasterLayerProperties(
    visibility: 'none',
    rasterOpacity: 0,
    rasterOpacityTransition: instantTransition,
  );
}
