@Tags(['preview'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/features/home/presentation/widgets/weather_sky/card_splash_field.dart';
import 'package:dpip/shared/fragment_shader_floats.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders the card rain — the film on the edge and the beads thrown off it —
/// to PNGs for eyeballing.
///
/// Development aid, not an assertion — tagged `preview` and skipped by
/// default. Run with:
///
/// ```
/// tool/dev/test.sh --run-skipped --tags preview \
///   test/shaders/card_rain_preview_test.dart
/// ```
///
/// One PNG per grade, each a column of frames a tenth of a second apart, at
/// three device pixels to the logical one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scale = 3.0;
  const width = 340.0;
  const headroom = 46.0;
  const cardHeight = 34.0;
  const corner = 24.0;
  const frames = 5;

  test('render card rain previews', () async {
    final program = await ui.FragmentProgram.fromAsset(
      'shaders/weather/card_film.frag',
    );
    final sprite = CardSplashField.buildSprite();
    Directory('build/sky_preview').createSync(recursive: true);

    const ambient = Color(0xFF5C6B7E);
    const grades = {'light': 0.3, 'moderate': 0.5, 'storm': 0.85};
    for (final grade in grades.entries) {
      final field = CardSplashField(seed: 11);
      // Run in so the first frame is already raining.
      for (var i = 0; i < 180; i++) {
        field.update(
          1 / 60,
          width: width,
          intensity: grade.value,
          inset: corner,
        );
      }

      const frameHeight = headroom + cardHeight + 10;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.scale(scale);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, width + 20, frameHeight * frames),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, frameHeight * frames),
            const [Color(0xFF55657A), Color(0xFF3B4757)],
          ),
      );
      for (var frame = 0; frame < frames; frame++) {
        for (var i = 0; i < 6; i++) {
          field.update(
            1 / 60,
            width: width,
            intensity: grade.value,
            inset: corner,
          );
        }
        canvas.save();
        canvas.clipRect(
          Rect.fromLTWH(0, frame * frameHeight, width + 20, frameHeight - 4),
        );
        canvas.translate(10, frame * frameHeight + headroom);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, width, cardHeight + 60),
            const Radius.circular(corner),
          ),
          Paint()..color = const Color(0x55FFFFFF),
        );

        // The film band: 16 lp above the flat edge down past the corner lap.
        const bandRise = 16.0;
        const band = bandRise + 4.0;
        final shader = program.fragmentShader();
        var i = 0;
        void set(double v) => shader.setFloatAt(i++, v);
        set(width);
        set(band);
        set(bandRise);
        set(corner);
        set(1 / scale);
        set(field.time);
        set(grade.value);
        set(3.7);
        set(ambient.r);
        set(ambient.g);
        set(ambient.b);
        set(1.0);
        set(1.0);
        set(14);
        field.writeImpacts(set);
        canvas.save();
        canvas.translate(0, -bandRise);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, width, band),
          Paint()..shader = shader,
        );
        canvas.restore();

        field.paint(
          canvas,
          sprite,
          tint: Color.lerp(ambient, const Color(0xFFFFFFFF), 0.55)!,
          opacity: 1,
        );
        canvas.restore();
      }
      final image = recorder.endRecording().toImageSync(
        ((width + 20) * scale).round(),
        (frameHeight * frames * scale).round(),
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/sky_preview/_card_rain_${grade.key}.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
      // ignore: avoid_print
      print('${grade.key}: ${field.liveCount} beads in the air');
    }
  });
}
