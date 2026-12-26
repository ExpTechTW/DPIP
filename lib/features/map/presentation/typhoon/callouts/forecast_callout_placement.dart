/// Where the typhoon forecast cards go: which points get one at a zoom, and a
/// free place above or below each point.
library;

import 'dart:math' as math;

import 'package:dpip/features/map/presentation/typhoon/callouts/forecast_callout_data.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:material_ui/material_ui.dart';

/// How many forecast points to skip between shown tips (1 = all).
///
/// Lower zoom ⇒ larger stride so cards don't stack. Thinning is anchored at
/// the first **viewport-visible** fix (see [pickedForecastIndices]).
int forecastCalloutStride(double zoom) {
  if (zoom >= 7) return 1;
  if (zoom >= 5.5) return 2; // every other from first visible
  if (zoom >= 4.5) return 3;
  return 4; // near floor: sparsest
}

/// First forecast index whose screen point lies in [viewport] (with pad).
///
/// Returns `-1` when none are visible.
int indexOfFirstVisibleForecast({
  required List<math.Point<num>> screens,
  required Size viewport,
  double pad = 40,
}) {
  for (var i = 0; i < screens.length; i++) {
    final x = screens[i].x.toDouble();
    final y = screens[i].y.toDouble();
    if (x >= -pad &&
        y >= -pad &&
        x <= viewport.width + pad &&
        y <= viewport.height + pad) {
      return i;
    }
  }
  return -1;
}

/// Indices to show: [firstVisible], then every [stride] along the track.
List<int> pickedForecastIndices({
  required int count,
  required int firstVisible,
  required int stride,
}) {
  if (count <= 0 || firstVisible < 0 || firstVisible >= count) {
    return const [];
  }
  final step = stride < 1 ? 1 : stride;
  return [
    for (var i = firstVisible; i < count; i++)
      if ((i - firstVisible) % step == 0) i,
  ];
}

/// Gap between forecast point and card edge (px).
const double _leaderGap = 36;

/// Fixed card width — keeps columns aligned across tips.
const double _cardW = 172;

/// A card with its place on the screen, and the point it belongs to.
class PlacedForecastCallout {
  const PlacedForecastCallout({
    required this.anchor,
    required this.tip,
    required this.width,
    required this.height,
    required this.above,
    required this.data,
    required this.selected,
  });

  final Offset anchor;
  final Offset tip;
  final double width;
  final double height;
  final bool above;
  final ForecastCalloutData data;
  final bool selected;
}

/// Places a card for the picked points of every track in [tracks].
///
/// [screens] are the projected points of all tracks, one track after the
/// other. Cards go above and below their points in turn, and move aside for
/// the cards already placed.
List<PlacedForecastCallout> placeForecastCallouts({
  required List<List<TrackForecast>> tracks,
  required List<math.Point<num>> screens,
  required int stride,
  required Size viewport,
  required TrackForecast? tapped,
}) {
  final placed = <PlacedForecastCallout>[];
  final boxes = <Rect>[];
  var k = 0;
  var offset = 0;
  for (final ordered in tracks) {
    final trackScreens = screens.sublist(offset, offset + ordered.length);
    offset += ordered.length;
    // Thin from the first on-screen fix — not track index 0 (may be off-map).
    final firstVisible = indexOfFirstVisibleForecast(
      screens: trackScreens,
      viewport: viewport,
    );
    if (firstVisible < 0) continue;
    final picked = pickedForecastIndices(
      count: ordered.length,
      firstVisible: firstVisible,
      stride: stride,
    );

    for (final i in picked) {
      final anchor = Offset(
        trackScreens[i].x.toDouble(),
        trackScreens[i].y.toDouble(),
      );
      if (anchor.dx < -40 ||
          anchor.dy < -40 ||
          anchor.dx > viewport.width + 40 ||
          anchor.dy > viewport.height + 40) {
        k++;
        continue;
      }
      final data = ForecastCalloutData.from(ordered[i]);
      final chipH = data.estimatedHeight;
      final pick = _pickVerticalTip(
        anchor: anchor,
        preferAbove: k.isEven,
        chipW: _cardW,
        chipH: chipH,
        occupied: boxes,
        viewport: viewport,
      );
      k++;
      boxes.add(Rect.fromLTWH(pick.tip.dx, pick.tip.dy, _cardW, chipH));
      placed.add(
        PlacedForecastCallout(
          anchor: anchor,
          tip: pick.tip,
          width: _cardW,
          height: chipH,
          above: pick.above,
          data: data,
          selected: tapped != null && tapped == ordered[i],
        ),
      );
    }
  }
  return placed;
}

({Offset tip, bool above}) _pickVerticalTip({
  required Offset anchor,
  required bool preferAbove,
  required double chipW,
  required double chipH,
  required List<Rect> occupied,
  required Size viewport,
}) {
  Offset place(bool above, {double xNudge = 0}) {
    final x = (anchor.dx - chipW / 2 + xNudge).clamp(
      4.0,
      viewport.width - chipW - 4,
    );
    final y = above
        ? (anchor.dy - chipH - _leaderGap).clamp(
            4.0,
            viewport.height - chipH - 4,
          )
        : (anchor.dy + _leaderGap).clamp(4.0, viewport.height - chipH - 4);
    return Offset(x, y);
  }

  bool fits(Offset tip) {
    final box = Rect.fromLTWH(tip.dx, tip.dy, chipW, chipH);
    return !occupied.any((o) => o.inflate(10).overlaps(box));
  }

  for (final above in [preferAbove, !preferAbove]) {
    for (final nudge in [0.0, 48.0, -48.0, 96.0, -96.0]) {
      final tip = place(above, xNudge: nudge);
      if (fits(tip)) return (tip: tip, above: above);
    }
  }
  return (tip: place(preferAbove), above: preferAbove);
}
