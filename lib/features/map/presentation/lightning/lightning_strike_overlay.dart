/// The lightning-strike marks themselves — the MapLibre source, symbol layer,
/// baked icons and snapshot cache that draw one 閃電 frame.
///
/// Split out of [LightningMapLayer] because the strikes have two homes now: the
/// standalone 閃電 timeline layer, and the radar echo's own lightning overlay,
/// which draws the snapshot matching whichever radar frame is on screen. Both
/// need the identical marks — the same age ramp, the same baked PNGs, the same
/// legend — so the drawing lives here once and each host supplies only *which*
/// frame to show.
///
/// Colour is age vs the frame clock (5 / 10 / 30 / 60 min); shape is type
/// (circle = cloud-to-cloud, cross = cloud-to-ground) — legacy look without map
/// sprites.
library;

import 'dart:ui' as ui;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/map/presentation/common/snapshot_mark_overlay.dart';
import 'package:dpip/features/weather/domain/lightning/lightning_snapshot.dart';
import 'package:dpip/features/weather/domain/lightning/meteor_lightning_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/map/base/map_icon_png.dart';
import 'package:dpip/shared/widgets/map/map_color_legend.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Draws lightning strikes on one map surface.
///
/// See [SnapshotMarkOverlay] for how a frame is fetched, cached and shown.
class LightningStrikeOverlay extends SnapshotMarkOverlay<LightningSnapshot> {
  LightningStrikeOverlay(this._repository, {super.namespace = 'lightning'})
    : super(logName: 'lightning');

  final MeteorLightningRepository _repository;

  static const String _imagePrefix = 'lightning';

  /// Age bucket → hex (legacy: red / yellow / green / blue).
  ///
  /// A getter rather than a `const` map: the strike marks are drawn by the
  /// app (the PNGs are baked from these very colours), so the ramp follows
  /// the colour-vision setting — and is re-read on every bake and every
  /// legend build, which is what keeps the two agreeing after a change.
  static Map<int, String> get _ageHex => {
    5: '#FF0000'.vision,
    10: '#FFFF00'.vision,
    30: '#00FF00'.vision,
    60: '#0000FF'.vision,
  };

  @override
  Future<Result<List<int>>> history() => _repository.history();

  @override
  Future<Result<LightningSnapshot>> fetch(int second) => _repository.at(second);

  /// The strike key, in the order the legend reads it.
  static List<SymbolLegendItem> legendItems(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ageHex = _ageHex;
    return [
      for (final minutes in const [5, 10, 30, 60]) ...[
        SymbolLegendItem(
          swatch: _LegendMark(
            color: colorFromHexRgb(ageHex[minutes]!)!,
            cross: true,
          ),
          label: l10n.lightningLegendCg(minutes),
        ),
        SymbolLegendItem(
          swatch: _LegendMark(
            color: colorFromHexRgb(ageHex[minutes]!)!,
            cross: false,
          ),
          label: l10n.lightningLegendCc(minutes),
        ),
      ],
    ];
  }

  @override
  Future<void> registerIcons(MapLibreMapController controller) async {
    final ageHex = _ageHex;
    // One pre-coloured PNG per shape × age bucket, black outline baked in —
    // the same trick as the wind arrows. MapLibre tints a plain (non-SDF)
    // image by *replacing* its RGB, which would erase a baked outline, so the
    // colour has to be baked too; the layer picks the image by feature.
    for (final kind in const ['dot', 'cross']) {
      for (final minutes in const [5, 10, 30, 60]) {
        final fill = colorFromHexRgb(ageHex[minutes]!)!;
        final bytes = kind == 'dot'
            ? await _renderDot(fill)
            : await _renderCross(fill);
        await controller.addImage(_imageId(kind, minutes), bytes, false);
      }
    }
  }

  static String _imageId(String kind, int minutes) =>
      '$_imagePrefix-$kind-$minutes';

  @override
  SymbolLayerProperties symbolProperties() => SymbolLayerProperties(
    // The image is picked by the feature's `icon` property (kind + age),
    // carrying the pre-baked colour + black outline — no `iconColor` tint,
    // which would replace the baked-in outline on a non-SDF image.
    iconImage: <Object>['get', 'icon'],
    iconOpacity: 0.85,
    iconAllowOverlap: true,
    iconIgnorePlacement: true,
    // Same visual weight as the wind arrows (~35–110 px on screen at
    // Taiwan overview zooms) — strikes have no speed dimension, so this is
    // a flat zoom ramp rather than the wind layer's per-speed nested one.
    iconSize: <Object>[
      'interpolate',
      <Object>['linear'],
      <Object>['zoom'],
      5,
      0.6,
      15,
      1.8,
    ],
  );

  @override
  bool drawsNothing(LightningSnapshot snapshot) => snapshot.strikes.isEmpty;

  @override
  Map<String, dynamic> geoJson(LightningSnapshot snapshot) {
    final features = <Map<String, dynamic>>[];
    for (final strike in snapshot.strikes) {
      final age = _ageBucket(snapshot.time, strike.time);
      final kind = strike.type == 1 ? 'cross' : 'dot';
      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [strike.longitude, strike.latitude],
        },
        'properties': {
          'kind': strike.type == 1 ? 'cg' : 'cc',
          'age': age,
          'icon': _imageId(kind, age),
        },
      });
    }
    return {'type': 'FeatureCollection', 'features': features};
  }

  /// Age of [strikeSec] relative to [snapshotSec], bucketed like legacy.
  static int _ageBucket(int snapshotSec, int strikeSec) {
    final age = snapshotSec - strikeSec;
    if (age < 5 * 60) return 5;
    if (age < 10 * 60) return 10;
    if (age < 30 * 60) return 30;
    return 60;
  }

  Future<Uint8List> _renderDot(Color fill) async {
    const size = 64.0;
    // Same proportional outline as the wind arrows (5.5 on a 96 px canvas ≈
    // 5.7 %): 4.0 on the smaller 64 px mark keeps the ring visibly as thick
    // after the layer scales both glyphs to the same on-screen size.
    const halo = 4.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // Black offset-outline baked in (like the wind arrows): the PNG carries the
    // bucket colour + black ring, and the layer shows it un-tinted so the ring
    // survives.
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size * 0.28 + halo,
      Paint()..color = const Color(0xFF000000).vision,
    );
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size * 0.28,
      Paint()..color = fill,
    );
    return encodeIconPng(recorder, size.toInt());
  }

  Future<Uint8List> _renderCross(Color fill) async {
    const size = 64.0;
    const thickness = 10.0;
    // Same proportional outline as the wind arrows — see [_renderDot].
    const halo = 4.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // Vertical + horizontal bars, black behind the colour (see [_renderDot]).
    RRect bar(double w, double h) => RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(size / 2, size / 2),
        width: w,
        height: h,
      ),
      const Radius.circular(2),
    );
    final black = Paint()..color = const Color(0xFF000000).vision;
    final fillPaint = Paint()..color = fill;
    canvas.drawRRect(bar(thickness + halo * 2, size * 0.7 + halo * 2), black);
    canvas.drawRRect(bar(size * 0.7 + halo * 2, thickness + halo * 2), black);
    canvas.drawRRect(bar(thickness, size * 0.7), fillPaint);
    canvas.drawRRect(bar(size * 0.7, thickness), fillPaint);
    return encodeIconPng(recorder, size.toInt());
  }
}

class _LegendMark extends StatelessWidget {
  const _LegendMark({required this.color, required this.cross});

  final Color color;
  final bool cross;

  @override
  Widget build(BuildContext context) {
    if (!cross) {
      return Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          // Same black outline the map icons bake in — pale strikes (yellow /
          // blue on the frosted card) need it to read as a mark.
          border: Border.all(color: Colors.black.vision, width: 1.2),
        ),
      );
    }
    return SizedBox(
      width: 12,
      height: 12,
      child: CustomPaint(painter: _CrossPainter(color)),
    );
  }
}

class _CrossPainter extends CustomPainter {
  _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Black bars first (thicker), the colour on top — the legend cross mirrors
    // the map marker's baked black outline.
    final paint = Paint()
      ..color = const Color(0xFF000000).vision
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawLine(Offset(c.dx, 1), Offset(c.dx, size.height - 1), paint);
    canvas.drawLine(Offset(1, c.dy), Offset(size.width - 1, c.dy), paint);
    paint
      ..color = color
      ..strokeWidth = 2.5;
    canvas.drawLine(Offset(c.dx, 1), Offset(c.dx, size.height - 1), paint);
    canvas.drawLine(Offset(1, c.dy), Offset(size.width - 1, c.dy), paint);
  }

  @override
  bool shouldRepaint(covariant _CrossPainter oldDelegate) =>
      oldDelegate.color != color;
}
