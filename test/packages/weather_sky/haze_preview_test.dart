@Tags(['preview'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/weather_sky.dart';

/// Renders the fog and blowing-sand layers to PNGs for eyeballing.
///
/// Development aid, not an assertion — tagged `preview` and skipped by
/// default. Run with:
///
/// ```
/// tool/dev/test.sh --run-skipped --tags preview \
///   test/packages/weather_sky/haze_preview_test.dart
/// ```
///
/// One PNG per layer: three moments side by side, each over a stand-in sky
/// with a few hard shapes in it so what the layer hides can be seen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const width = 270.0;
  const height = 585.0;
  const times = [0.0, 6.0, 12.0];

  void backdrop(ui.Canvas canvas, Color top, Color bottom) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, height), [
          top,
          bottom,
        ]),
    );
    // Stand-in clouds and a skyline.
    final cloud = Paint()..color = const Color(0x66FFFFFF);
    canvas.drawOval(const Rect.fromLTWH(20, 70, 150, 46), cloud);
    canvas.drawOval(const Rect.fromLTWH(120, 150, 170, 52), cloud);
    final dark = Paint()..color = const Color(0x55101820);
    canvas.drawRect(const Rect.fromLTWH(30, 380, 40, 205), dark);
    canvas.drawRect(const Rect.fromLTWH(110, 330, 54, 255), dark);
    canvas.drawRect(const Rect.fromLTWH(200, 410, 46, 175), dark);
  }

  Future<void> sheet(
    String name,
    void Function(ui.Canvas canvas, double time) draw,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var i = 0; i < times.length; i++) {
      canvas.save();
      canvas.translate(i * (width + 6), 0);
      canvas.clipRect(const Rect.fromLTWH(0, 0, width, height));
      draw(canvas, times[i]);
      canvas.restore();
    }
    final image = recorder.endRecording().toImageSync(
      ((width + 6) * times.length).round(),
      height.round(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/sky_preview').createSync(recursive: true);
    File('build/sky_preview/$name.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  }

  test('render fog previews', () async {
    final program = await ui.FragmentProgram.fromAsset(
      'packages/weather_sky/shaders/weather/fog.frag',
    );
    for (final density in [0.85, 0.3]) {
      await sheet('_fog_${(density * 100).round()}', (canvas, time) {
        backdrop(canvas, const Color(0xFF7F8A96), const Color(0xFFA9AFB6));
        final shader = program.fragmentShader();
        var i = 0;
        void set(double v) => shader.setFloatAt(i++, v);
        set(width);
        set(height);
        set(time);
        set(density);
        set(0.1);
        set(0);
        set(0.80);
        set(0.83);
        set(0.86);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, width, height),
          Paint()..shader = shader,
        );
      });
    }
  });

  test('render sand previews', () async {
    final program = await ui.FragmentProgram.fromAsset(
      'packages/weather_sky/shaders/weather/sand.frag',
    );
    await sheet('_sand', (canvas, time) {
      backdrop(canvas, const Color(0xFF9A8259), const Color(0xFFC2A66F));
      final shader = program.fragmentShader();
      var i = 0;
      void set(double v) => shader.setFloatAt(i++, v);
      set(width);
      set(height);
      set(time);
      set(0.9);
      set(0.55);
      set(0.78);
      set(0.66);
      set(0.44);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, width, height),
        Paint()..shader = shader,
      );
    });
  });
}
