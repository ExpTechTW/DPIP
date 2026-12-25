import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';
import 'package:seedlink/src/widgets/spectrogram_raster.dart';
import 'package:seedlink/widgets.dart';

const _span = Duration(minutes: 5);
const _style = SeismicPlotStyle(
  surface: Color(0xFF000000),
  trace: Color(0xFF0000FF),
  grid: Color(0xFF00FF00),
  label: TextStyle(fontSize: 10, color: Color(0xFFFF0000)),
  ramp: [Color(0xFF000000), Color(0xFFFFFFFF)],
);

/// Two device pixels to the second and ten to the hertz, above an axis of 14.
const _size = Size(300, 139);
const _plotHeight = 250;

final _t0 = DateTime.utc(2026, 12, 25, 14, 0, 30);

DateTime _at(double seconds) =>
    _t0.add(Duration(microseconds: (seconds * 1e6).round()));

/// Quiet noise from [from] to [to] seconds, with a loud [hertz] in between
/// [on] and [off].
void _fill(
  TraceWindow trace, {
  double from = 0,
  double to = 300,
  double hertz = 10,
  double on = 0,
  double off = 0,
  double noise = 1e-3,
}) {
  final random = math.Random(1);
  trace.add(
    _at(from),
    50,
    Float64List.fromList([
      for (var i = (from * 50).round(); i < (to * 50).round(); i++)
        noise * (random.nextDouble() - 0.5) +
            (i >= on * 50 && i < off * 50
                ? math.sin(2 * math.pi * hertz * i / 50)
                : 0),
    ]),
  );
}

/// How bright a device pixel is, 0 to 255; the ramp is grey.
typedef _Shot = int Function(int x, int y);

int _y(double hertz) => (_plotHeight - hertz * 10).round();

void main() {
  late TraceWindow trace;
  late ChangeNotifier repaint;
  setUp(() {
    trace = TraceWindow(span: _span);
    repaint = ChangeNotifier();
  });

  Future<void> show(
    WidgetTester tester,
    Spectrogram spectrogram, {
    Listenable? on,
    double end = 299.9,
    SeismicPlotStyle style = _style,
    Size size = _size,
    double textScale = 1,
    FrequencyBand? band,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        devicePixelRatio: 2,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Center(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: SizedBox.fromSize(
            size: size,
            child: SpectrogramView(
              spectrogram: spectrogram,
              span: _span,
              now: () => _at(end),
              repaint: on ?? repaint,
              style: style,
              low: -100,
              high: 0,
              band: band,
              formatTime: (time) => '${time.hour}:${time.minute}',
              formatFrequency: (hertz) => '$hertz',
            ),
          ),
        ),
      ),
    ),
  );

  /// Lets a decode come to its end, and paints what came of it.
  Future<void> decode(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump();
    }
  }

  Future<_Shot> shoot(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')))
            .toImage(pixelRatio: 2);
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return (int x, int y) => bytes!.getUint8((y * width + x) * 4 + 1);
      }))!;

  testWidgets('a tone is at its time and its frequency', (tester) async {
    _fill(trace, on: 100, off: 200);
    await show(tester, Spectrogram(trace));
    await decode(tester);
    final shot = await shoot(tester);

    expect(shot(300, _y(10)), greaterThan(240));
    expect(shot(300, _y(5)), lessThan(150));
    expect(shot(300, _y(15)), lessThan(150));
    // A spectrum takes in five seconds, so its edge is that soft.
    expect(shot(190, _y(10)), lessThan(150));
    expect(shot(210, _y(10)), greaterThan(240));
    expect(shot(390, _y(10)), greaterThan(240));
    expect(shot(410, _y(10)), lessThan(150));
  });

  testWidgets('a band fills the height, whatever the sample rate', (
    tester,
  ) async {
    for (final rate in [20.0, 50.0, 100.0]) {
      final trace = TraceWindow(span: _span)
        ..add(
          _at(0),
          rate,
          Float64List.fromList([
            for (var i = 0; i < 300 * rate; i++)
              math.sin(2 * math.pi * 4 * i / rate),
          ]),
        );
      await show(tester, Spectrogram(trace), band: (low: 1, high: 10));
      await decode(tester);
      final shot = await shoot(tester);
      // 4 Hz is a third of the way from 1 to 10.
      int y(double hertz) => (_plotHeight * (10 - hertz) / 9).round();
      expect(shot(300, y(4)), greaterThan(240), reason: '$rate Hz');
      for (final hertz in [1.1, 2.0, 3.0, 5.0, 7.0, 9.9]) {
        expect(shot(300, y(hertz)), lessThan(200), reason: '$rate, $hertz Hz');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('scrolls with the clock when no data comes', (tester) async {
    _fill(trace, on: 100, off: 200);
    final spectrogram = Spectrogram(trace);
    await show(tester, spectrogram);
    await decode(tester);
    await show(tester, spectrogram, end: 399.9);
    await decode(tester);
    final shot = await shoot(tester);
    expect(shot(100, _y(10)), greaterThan(240));
    expect(shot(210, _y(10)), lessThan(150));
    // Nothing is drawn past the last column, two and a half seconds before the
    // end of the data.
    for (var y = 0; y < _plotHeight; y++) {
      expect(shot(400, y), 0);
    }
  });

  testWidgets('nothing is drawn in a gap', (tester) async {
    _fill(trace, to: 100);
    _fill(trace, from: 150);
    await show(tester, Spectrogram(trace));
    await decode(tester);
    final shot = await shoot(tester);
    int brightest(int x) =>
        [for (var y = 0; y < _plotHeight; y++) shot(x, y)].reduce(math.max);
    for (var x = 204; x <= 296; x += 4) {
      expect(brightest(x), 0, reason: 'column $x');
    }
    expect(brightest(180), greaterThan(0));
    expect(brightest(320), greaterThan(0));
  });

  testWidgets('has the time axis of the waveform', (tester) async {
    _fill(trace);
    await show(tester, Spectrogram(trace));
    final below = await shoot(tester);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(devicePixelRatio: 2),
        child: Center(
          child: RepaintBoundary(
            key: const Key('shot'),
            child: SizedBox.fromSize(
              size: _size,
              child: WaveformView(
                trace: trace,
                span: _span,
                now: () => _at(299.9),
                repaint: repaint,
                style: _style,
                formatTime: (time) => '${time.hour}:${time.minute}',
                formatAmplitude: (amplitude) => '$amplitude',
              ),
            ),
          ),
        ),
      ),
    );
    final above = await shoot(tester);
    for (var y = _plotHeight; y < 278; y++) {
      for (var x = 0; x < 600; x++) {
        expect(below(x, y), above(x, y), reason: '$x, $y');
      }
    }
  });

  testWidgets('a picture from before a restart is not shown', (tester) async {
    _fill(trace, on: 0, off: 300);
    final spectrogram = Spectrogram(trace);
    await show(tester, spectrogram);
    await decode(tester);
    expect((await shoot(tester))(300, _y(10)), greaterThan(240));

    // Restarted, and painted for another reason before the view hears of it.
    trace.clear();
    _fill(trace, hertz: 20, on: 0, off: 300);
    const style = SeismicPlotStyle(
      surface: Color(0xFF000000),
      trace: Color(0xFF0000FF),
      grid: Color(0xFF00FF00),
      label: TextStyle(fontSize: 11, color: Color(0xFFFF0000)),
      ramp: [Color(0xFF000000), Color(0xFFFFFFFF)],
    );
    await show(tester, spectrogram, style: style);
    expect((await shoot(tester))(300, _y(10)), 0);
    await decode(tester);
    final shot = await shoot(tester);
    expect(shot(300, _y(10)), lessThan(150));
    expect(shot(300, _y(20)), greaterThan(240));
  });

  testWidgets('decodes one at a time, ends with the newest, leaks none', (
    tester,
  ) async {
    var made = 0;
    var alive = 0;
    ui.Image.onCreate = (_) {
      made++;
      alive++;
    };
    ui.Image.onDispose = (_) => alive--;
    addTearDown(() => ui.Image.onCreate = ui.Image.onDispose = null);

    _fill(trace, to: 200);
    await show(tester, Spectrogram(trace));
    // Ten updates during the first decode; the tone comes with the last.
    for (var i = 0; i < 10; i++) {
      _fill(trace, from: 200 + i * 10, to: 210 + i * 10, on: 290, off: 300);
      repaint.notifyListeners();
    }
    await decode(tester);
    expect(made, 2);
    expect(alive, 1);

    repaint.notifyListeners();
    await decode(tester);
    expect(made, 2, reason: 'there was nothing new');

    // Gone in the middle of a decode.
    trace.clear();
    _fill(trace);
    repaint.notifyListeners();
    await tester.pumpWidget(const SizedBox());
    repaint.notifyListeners();
    await decode(tester);
    expect(made, 3);
    expect(alive, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the newest of the updates is what stays', (tester) async {
    _fill(trace, to: 200);
    await show(tester, Spectrogram(trace));
    for (var i = 0; i < 10; i++) {
      _fill(trace, from: 200 + i * 10, to: 210 + i * 10, on: 280, off: 300);
      repaint.notifyListeners();
    }
    await decode(tester);
    expect((await shoot(tester))(580, _y(10)), greaterThan(240));
  });

  testWidgets('follows a new spectrogram and a new repaint', (tester) async {
    _fill(trace, on: 0, off: 300);
    await show(tester, Spectrogram(trace));
    await decode(tester);
    final other = TraceWindow(span: _span);
    _fill(other, to: 200, hertz: 20, on: 0, off: 300);
    final next = ChangeNotifier();
    final spectrogram = Spectrogram(other);
    await show(tester, spectrogram, on: next);
    await decode(tester);
    var shot = await shoot(tester);
    expect(shot(200, _y(10)), lessThan(150));
    expect(shot(200, _y(20)), greaterThan(240));
    expect(shot(500, _y(20)), 0);

    final columns = spectrogram.endColumn;
    _fill(other, from: 200, hertz: 20, on: 0, off: 300);
    repaint.notifyListeners();
    await decode(tester);
    expect(spectrogram.endColumn, columns);
    next.notifyListeners();
    await decode(tester);
    shot = await shoot(tester);
    expect(shot(500, _y(20)), greaterThan(240));
  });

  testWidgets('labels frequencies up to Nyquist, as many as have room', (
    tester,
  ) async {
    _fill(trace);
    final spectrogram = Spectrogram(trace);
    Future<List<String>> labels({
      double textScale = 1,
      double height = 260,
      FrequencyBand? band,
    }) async {
      final asked = <String>[];
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            devicePixelRatio: 2,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Center(
            child: SizedBox(
              width: 320,
              height: height,
              child: SpectrogramView(
                spectrogram: spectrogram,
                span: _span,
                now: () => _at(299.9),
                repaint: repaint,
                style: _style,
                low: -100,
                high: 0,
                band: band,
                formatTime: (_) => '',
                formatFrequency: (hertz) {
                  asked.add('$hertz');
                  return '$hertz';
                },
              ),
            ),
          ),
        ),
      );
      return asked;
    }

    expect(await labels(), ['5.0', '10.0', '15.0', '20.0', '25.0']);
    expect(await labels(textScale: 2), ['10.0', '20.0']);
    expect(await labels(height: 120), ['10.0', '20.0']);
    expect(await labels(height: 10), isEmpty);
    const band = (low: 1.0, high: 10.0);
    expect(await labels(height: 140, band: band), [
      for (var hertz = 2; hertz <= 10; hertz += 2) '$hertz.0',
    ]);
    expect(await labels(band: band), [
      for (var hertz = 2; hertz <= 10; hertz++) '$hertz.0',
    ]);
  });

  /// A picture of [columns], one byte of red per pixel, top row first.
  Future<List<int>> render(
    Spectrogram spectrogram,
    (int, int) columns, {
    List<Color> ramp = const [Color(0xFF000000), Color(0xFFFFFFFF)],
    double low = -100,
    double high = 0,
  }) async {
    final (first, end) = columns;
    final image = await SpectrogramRaster().render(
      spectrogram,
      first,
      end,
      firstBin: 0,
      endBin: spectrogram.bins,
      ramp: ramp,
      low: low,
      high: high,
    );
    final bytes = (await image.toByteData())!;
    image.dispose();
    return [
      for (var at = 0; at < bytes.lengthInBytes; at += 4) bytes.getUint8(at),
    ];
  }

  test('a level has the same colour whatever else is in view', () async {
    _fill(trace, to: 100, noise: 1);
    _fill(trace, from: 100, noise: 100);
    final spectrogram = Spectrogram(trace)..update();
    final alone = await render(spectrogram, (60, 61));
    final beside = await render(spectrogram, (60, 160));
    expect(alone, [for (var y = 0; y < spectrogram.bins; y++) beside[y * 100]]);
  });

  test('the ramp is between the two levels, and ends there', () async {
    _fill(trace, noise: 1);
    final spectrogram = Spectrogram(trace)..update();
    final columns = (0, spectrogram.endColumn);
    // Noise of this strength is at -25 dB on average.
    expect(await render(spectrogram, columns, high: -90), everyElement(255));
    expect(
      await render(spectrogram, columns, low: 20, high: 90),
      everyElement(0),
    );
    // Half transparent red is premultiplied: 128 and not 255.
    const red = [Color(0x00FF0000), Color(0x80FF0000)];
    final levels = await render(spectrogram, columns, ramp: red)
      ..sort();
    expect(levels[levels.length ~/ 2], closeTo(0.75 * 128, 6));
    expect(levels.last, lessThan(128));
  });
}
