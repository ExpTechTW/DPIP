import 'package:dpip/features/home/presentation/home_sheet_extent.dart';

/// Pure choreography of the Home chrome as the sheet climbs from collapsed (0)
/// to full (1).
///
/// Every layer that dresses the Home backdrop reads these same thresholds so the
/// pieces move in step: the feature sheet reveals its weather, the shared region
/// bar blends then dismisses, and the app shell's bottom nav slides away. Lives
/// in the Home feature but stays free of presentation deps (beyond
/// [HomeSheetExtent]) so `app/`'s shell can reach it without importing widgets.
///
/// The sequence, by extent, is deliberately staged:
///  - the bottom nav clears out first ([navDismiss], as the sheet commits up),
///  - the weather appears and the region bar blends into it ([weatherReveal] /
///    [regionBlend]),
///  - the region bar finally slides away once the rising sheet invades it
///    ([regionDismiss]).
class HomeChrome {
  const HomeChrome._();

  /// Extent at which the weather backdrop starts to appear.
  static const double _weatherFrom = 0.85;

  /// Extent window over which the bottom nav slides down and fades out — it is
  /// the first chrome to clear, as the sheet commits upward.
  static const double _navFrom = 0.7;
  static const double _navTo = 0.9;

  /// Extent at which the rising sheet's top invades the region bar, so it slides
  /// up and fades out over the remaining travel to full.
  static const double _regionDismissFrom = 0.93;

  /// How far under the full detent [sheetCovers] still holds.
  ///
  /// Not a visual tolerance — at this slack the exposed strip is a few
  /// thousandths of a physical pixel on the tallest phone. It only absorbs
  /// arithmetic: a fling reaches the top as a sum of per-tick deltas, and the
  /// sheet can come to rest an ulp or two short of `1.0`.
  static const double _coverSlack = 1e-6;

  /// How long the sheet has to rest at a covering extent before the map behind
  /// it is parked (taken out of the frame and its renderer stopped).
  ///
  /// This is the whole hysteresis, and it is in time because it cannot be in
  /// space: the way out has no slack to give (see [sheetCovers]), so the map is
  /// restored on the first tick that leaves full. The dwell is what keeps a
  /// pass through the top — a drag that touches full and comes back, a finger
  /// resting there and wobbling a pixel — from stopping and restarting a native
  /// renderer each time. It also keeps the park off the frame the sheet lands
  /// on, where the sky is finishing its own reveal.
  static const Duration coverSettle = Duration(milliseconds: 500);

  /// Weather backdrop reveal, `0` (hidden) → `1` (full).
  static double weatherReveal(double extent) => _ramp(extent, _weatherFrom, 1);

  /// Whether the weather backdrop should be playing (any of it revealed).
  static bool weatherActive(double extent) => extent > _weatherFrom;

  /// Map dim progress, `0` (at rest) → `1` (by the time the weather starts to
  /// reveal). The consumer scales this onto its own peak — the exposed map
  /// darkens as the sheet climbs so its cards gain contrast against a quieter
  /// backdrop; it tops out at [_weatherFrom] so the sky is never dimmed once it
  /// takes over.
  static double mapDim(double extent) =>
      _ramp(extent, HomeSheetExtent.rest, _weatherFrom);

  /// Whether the sheet hides the **whole** map backdrop at [extent] — so that
  /// nothing drawn under it can reach the screen.
  ///
  /// True at the full detent only. Three things would each let the map through
  /// below it, and all three end exactly there rather than a little before:
  ///
  ///  - **Geometry.** The sheet and the map fill the same `Stack`; the sheet is
  ///    bottom-aligned and `extent` of its height, so `1 - extent` of the map
  ///    stands clear above its top edge.
  ///  - **Corners.** The sheet's top corners stay rounded until its flush ramp
  ///    reaches 1, which is at full.
  ///  - **Paint.** Under the sky the sheet draws one surface-coloured box whose
  ///    alpha climbs linearly from its resting translucency to 1 over the whole
  ///    travel. It is opaque at full and at no extent below it; the sky above
  ///    it is revealed by an opacity that also tops out at full.
  ///
  /// So this is not [HomeSheetExtent.isAtTop]: that one is a snap tolerance of
  /// 2 % of the screen for chrome that may flip a little early, and 2 % of a
  /// phone is a 17 px band of map.
  ///
  /// Anything keyed on this may stop drawing what is beneath the sheet. It must
  /// be re-derived if the sheet ever stops painting an opaque full-size box at
  /// full extent.
  static bool sheetCovers(double extent) =>
      extent >= HomeSheetExtent.max - _coverSlack;

  /// Bottom-nav dismissal, `0` (shown) → `1` (slid away) — the first to clear.
  static double navDismiss(double extent) => _ramp(extent, _navFrom, _navTo);

  /// Region-bar blend into the backdrop, `0` (opaque surface) → `1` (transparent
  /// with sky-aware badge ink) — tracks the weather reveal so the bar dissolves in step
  /// with the weather appearing behind it.
  static double regionBlend(double extent) => weatherReveal(extent);

  /// Region-bar dismissal, `0` (shown) → `1` (slid up and gone) — the last
  /// chrome to clear, once the rising sheet invades it.
  static double regionDismiss(double extent) =>
      _ramp(extent, _regionDismissFrom, 1);

  static double _ramp(double x, double from, double to) =>
      ((x - from) / (to - from)).clamp(0.0, 1.0);
}
