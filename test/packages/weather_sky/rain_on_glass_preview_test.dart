@Tags(['preview'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather_sky/weather_sky.dart';

/// Renders the rain-on-glass refraction to PNGs for eyeballing.
///
/// Development aid as much as an assertion — tagged `preview` and skipped by
/// default. Run with:
///
/// ```
/// tool/dev/test.sh --run-skipped --tags preview \
///   test/packages/weather_sky/rain_on_glass_preview_test.dart
/// ```
///
/// Each PNG is one grade: the untouched card on the left, the wet one on the
/// right, at device-pixel scale inside the shader's fixed 1080 frame.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const w = 720, h = 520;

  /// Stand-in "card": text-like bars and real text on a panel, so the
  /// refraction has something to bend.
  ui.Image buildContent() {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFF2A3550),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(24, 24, w - 48.0, h - 48.0),
        const Radius.circular(36),
      ),
      Paint()..color = const Color(0xFF19233A),
    );
    for (var i = 0; i < 7; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(64, 72.0 + i * 58, 420 - (i % 3) * 80.0, 22),
          const Radius.circular(11),
        ),
        Paint()..color = const Color(0xFFBFD0E8),
      );
      canvas.drawCircle(
        Offset(600, 83.0 + i * 58),
        20,
        Paint()..color = const Color(0xFF62D0C0),
      );
    }
    return recorder.endRecording().toImageSync(w, h);
  }

  test('rain-on-glass refracts its input', () async {
    final content = buildContent();
    final program = await ui.FragmentProgram.fromAsset(
      'packages/weather_sky/shaders/weather/rain_on_glass.frag',
    );

    ui.Image render(List<double> grade, double alpha, double time) {
      final shader = program.fragmentShader();
      var i = 0;
      void f(double v) => shader.setFloatAt(i++, v);
      f(w.toDouble());
      f(h.toDouble());
      f(1080);
      f(1080);
      f(time);
      grade.forEach(f);
      f(alpha);
      shader.setImageSampler(0, content);
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..shader = shader,
      );
      final image = recorder.endRecording().toImageSync(w, h);
      shader.dispose();
      return image;
    }

    Future<List<int>> pixels(ui.Image image) async =>
        (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
            .asUint8List();

    // static size / amount / speed, running size / amount / speed — the three
    // grades in `rain_on_glass.dart`.
    const grades = <String, List<double>>{
      'drizzle': [0.5, 0.5, 1.0, 0.85, 0.6, 0.4],
      'steady': [0.8, 0.8, 1.5, 1.0, 0.7, 1.0],
      'downpour': [1.0, 1.0, 2.0, 1.4, 1.0, 1.3],
    };

    Directory('build/sky_preview').createSync(recursive: true);
    final dry = await pixels(render(grades['steady']!, 0, 6));
    for (final entry in grades.entries) {
      final off = render(entry.value, 0, 6);
      final on = render(entry.value, 1, 6);
      final wet = await pixels(on);
      var displaced = 0;
      for (var k = 0; k < dry.length; k += 4) {
        if ((dry[k] - wet[k]).abs() > 6) displaced++;
      }
      // ignore: avoid_print
      print('${entry.key}: $displaced / ${dry.length ~/ 4} pixels displaced');

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImage(off, Offset.zero, Paint());
      canvas.drawImage(on, Offset(w + 10.0, 0), Paint());
      final sheet = recorder.endRecording().toImageSync(w * 2 + 10, h);
      final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
      File('build/sky_preview/_rain_glass_${entry.key}.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
      expect(
        displaced,
        greaterThan(500),
        reason: '${entry.key} should displace content',
      );
    }

    // Alpha 0 is the identity: the dry render is the content itself.
    final source = await pixels(content);
    var changed = 0;
    for (var k = 0; k < dry.length; k++) {
      if ((dry[k] - source[k]).abs() > 1) changed++;
    }
    expect(changed, 0, reason: 'uAlpha 0 must pass the card through');
  });
}
