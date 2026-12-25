import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';
import 'package:seedlink/widgets.dart';

const _span = Duration(minutes: 5);
const _size = Size(300, 160);
const _trace = Color(0xFF0000FF);
const _grid = Color(0xFF00FF00);
const _label = Color(0xFFFF0000);
const _style = SeismicPlotStyle(
  surface: Color(0xFFFFFFFF),
  trace: _trace,
  grid: _grid,
  label: TextStyle(fontSize: 10, color: _label),
  ramp: [Color(0xFF000000), Color(0xFFFFFFFF)],
);

/// Five minutes with whole minutes at 30, 90, 150, 210 and 270 s.
final _t0 = DateTime.utc(2026, 12, 25, 14, 0, 30);

DateTime _at(double seconds) =>
    _t0.add(Duration(microseconds: (seconds * 1e6).round()));

Float64List _samples(int count, double Function(int i) value) =>
    Float64List.fromList([for (var i = 0; i < count; i++) value(i)]);

String _time(DateTime time) => '${time.hour}:${time.minute}'.padRight(5, '0');
String _amplitude(double amplitude) => '$amplitude';

/// The view as it was painted, one pixel per device pixel.
class _Picture {
  _Picture(this.width, this.height, this._bytes);

  final int width;
  final int height;
  final ByteData _bytes;

  Color at(int x, int y) {
    final rgba = _bytes.getUint32((y * width + x) * 4);
    return Color(rgba >> 8 | (rgba & 0xFF) << 24);
  }

  /// The rows of column [x] that are [color].
  List<int> rows(int x, Color color) => [
    for (var y = 0; y < height; y++)
      if (at(x, y) == color) y,
  ];

  /// The columns with [color] anywhere between rows [top] and [bottom].
  List<int> columns(Color color, {int top = 0, int? bottom}) => [
    for (var x = 0; x < width; x++)
      if ([for (var y = top; y < (bottom ?? height); y++) at(x, y)]
          .contains(color))
        x,
  ];
}

/// [columns] as runs without a hole wider than [hole]. The test font's squares
/// have a blurred pixel between them, so a label needs 1.
List<(int, int)> _runs(List<int> columns, {int hole = 0}) {
  final runs = <(int, int)>[];
  for (final x in columns) {
    if (runs.isNotEmpty && x - runs.last.$2 <= hole + 1) {
      runs.last = (runs.last.$1, x);
    } else {
      runs.add((x, x));
    }
  }
  return runs;
}

void main() {
  late TraceWindow trace;
  late ChangeNotifier repaint;
  var paints = 0;

  DateTime now() {
    paints++;
    return _at(299.9);
  }

  setUp(() {
    trace = TraceWindow(span: _span);
    repaint = ChangeNotifier();
    paints = 0;
  });

  Widget view({
    TraceWindow? of,
    Listenable? on,
    SeismicPlotStyle style = _style,
    DateTime Function()? at,
    String Function(double)? formatAmplitude,
  }) => WaveformView(
    trace: of ?? trace,
    span: _span,
    now: at ?? now,
    repaint: on ?? repaint,
    style: style,
    formatTime: _time,
    formatAmplitude: formatAmplitude ?? _amplitude,
  );

  Future<void> show(
    WidgetTester tester,
    Widget view, {
    Size size = _size,
    double textScale = 1,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        devicePixelRatio: 2,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Center(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: SizedBox.fromSize(size: size, child: view),
        ),
      ),
    ),
  );

  Future<_Picture> shoot(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')))
            .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        final picture = _Picture(image.width, image.height, bytes!);
        image.dispose();
        return picture;
      }))!;

  testWidgets('a spike is where its time is, and a gap is left out', (
    tester,
  ) async {
    // Two device pixels to the second.
    trace
      ..add(_at(0), 50, _samples(10000, (i) => i == 5000 ? 8 : 0))
      ..add(_at(230), 50, _samples(3500, (_) => 0));
    await show(tester, view());
    final shot = await shoot(tester);

    final zero = shot.rows(100, _trace);
    expect(zero.length, inInclusiveRange(1, 3));
    final spike = shot.rows(200, _trace);
    // 8 of 10 up, from a plot of 160 less 14 of axis and 10 of label.
    expect(zero.first - spike.first, closeTo(0.8 * 136, 2));
    expect(shot.rows(198, _trace), zero);
    expect(shot.rows(202, _trace), zero);

    expect(_runs(shot.columns(_trace)), [(0, 399), (460, 599)]);
    // The zero line runs through the gap.
    expect(shot.rows(430, _grid), hasLength(1));
    expect(zero, contains(shot.rows(430, _grid).single));
  });

  testWidgets('a steep flank has no holes', (tester) async {
    trace.add(_at(0), 50, _samples(15000, (i) => i < 7500 ? -9 : 9));
    await show(tester, view());
    final shot = await shoot(tester);
    final flank = {...shot.rows(299, _trace), ...shot.rows(300, _trace)};
    expect(flank.length, greaterThan(200));
    expect(flank.reduce(math.max) - flank.reduce(math.min) + 1, flank.length);
  });

  testWidgets('fewer samples than pixels still make a line', (tester) async {
    // A sample every 3⅓ seconds, which is 6⅔ pixels; ten are missing.
    trace
      ..add(_at(0), 0.3, _samples(50, (i) => i.isEven ? 3 : -3))
      ..add(_at(200), 0.3, _samples(30, (i) => i.isEven ? 3 : -3));
    await show(tester, view());
    final shot = await shoot(tester);
    final runs = _runs(shot.columns(_trace));
    expect(runs, hasLength(2));
    expect(runs[0], (0, 326));
    expect(runs[1].$1, 400);
  });

  testWidgets('the scale is a 1-2-5 step around the mean', (tester) async {
    for (final (peak, full) in [
      (0.0007, 0.001),
      (1.0, 1.0),
      (1.01, 2.0),
      (4.2, 5.0),
      (73.0, 100.0),
    ]) {
      final asked = <double>[];
      final of = TraceWindow(span: _span)
        ..add(
          _at(0),
          50,
          _samples(15000, (i) => 5000 + (i.isEven ? peak : -peak)),
        );
      await show(
        tester,
        view(
          of: of,
          formatAmplitude: (amplitude) {
            asked.add(amplitude);
            return '';
          },
        ),
      );
      expect(asked, [closeTo(full, full * 1e-9)], reason: 'peak $peak');
    }
  });

  testWidgets('an empty trace is an axis and a zero line', (tester) async {
    await show(
      tester,
      view(formatAmplitude: (_) => fail('there is no scale to label')),
    );
    final shot = await shoot(tester);
    expect(shot.columns(_trace), isEmpty);
    expect(shot.rows(100, _grid), hasLength(1));
    expect(shot.columns(_label), isNotEmpty);
  });

  testWidgets('minutes are marked where they are', (tester) async {
    await show(tester, view());
    final shot = await shoot(tester);
    // Right above the axis there is only the grid.
    expect(shot.columns(_grid, top: 280, bottom: 290), [
      60, 180, 300, 420, 540, //
    ]);
    final labels = _runs(shot.columns(_label, top: 300), hole: 1);
    expect(labels, hasLength(5));
    for (final (i, (left, right)) in labels.indexed) {
      expect((left + right) / 2, closeTo(60 + 120 * i, 1));
    }
  });

  testWidgets('labels neither touch nor get cut', (tester) async {
    for (final (width, scale) in [
      (320.0, 1.0),
      (320.0, 2.0),
      (200.0, 1.0),
      (150.0, 2.0),
    ]) {
      for (var second = 0; second < 60; second += 7) {
        await show(
          tester,
          view(at: () => _at(299.9 + second)),
          size: Size(width, 160),
          textScale: scale,
        );
        final shot = await shoot(tester);
        final labels = _runs(
          shot.columns(_label, top: 320 - (20 * scale).round()),
          hole: 1,
        );
        final reason = '$width wide, scale $scale, $second s';
        // The narrowest has times when no minute is far enough from both edges.
        if (width > 200) expect(labels, isNotEmpty, reason: reason);
        for (final (left, right) in labels) {
          // Five squares, as the test font draws them: whole and apart.
          expect(right - left + 1, closeTo(100 * scale, 2), reason: reason);
        }
      }
    }
  });

  testWidgets('repaints when told to, and only then', (tester) async {
    await show(tester, view());
    expect(paints, 1);
    trace.add(_at(0), 50, _samples(100, (_) => 1));
    await tester.pump(const Duration(seconds: 5));
    await show(tester, view());
    expect(paints, 1);
    repaint.notifyListeners();
    await tester.pump();
    expect(paints, 2);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('follows a new trace, style, clock and repaint', (tester) async {
    await show(tester, view());
    final other = TraceWindow(span: _span)
      ..add(_at(0), 50, _samples(15000, (i) => i.isEven ? 1 : -1));
    await show(tester, view(of: other));
    expect((await shoot(tester)).columns(_trace), hasLength(600));

    const orange = Color(0xFFFF8000);
    const style = SeismicPlotStyle(
      surface: Color(0xFFFFFFFF),
      trace: orange,
      grid: _grid,
      label: TextStyle(fontSize: 10, color: _label),
      ramp: [Color(0xFF000000), Color(0xFFFFFFFF)],
    );
    await show(tester, view(of: other, style: style));
    expect((await shoot(tester)).columns(orange), hasLength(600));

    // Half of the window later, half of the trace is left.
    DateTime later() => _at(449.9);
    await show(tester, view(of: other, style: style, at: later));
    expect((await shoot(tester)).columns(orange), hasLength(300));

    final next = ChangeNotifier();
    await show(tester, view(on: next));
    paints = 0;
    repaint.notifyListeners();
    await tester.pump();
    expect(paints, 0);
    next.notifyListeners();
    await tester.pump();
    expect(paints, 1);
  });

  test('styles are equal by value, the ramp included', () {
    SeismicPlotStyle style(int last) => SeismicPlotStyle(
      surface: const Color(0xFFFFFFFF),
      trace: _trace,
      grid: _grid,
      label: const TextStyle(fontSize: 10),
      ramp: [const Color(0xFF000000), Color(last)],
    );
    expect(style(0xFFFFFFFF), style(0xFFFFFFFF));
    expect(style(0xFFFFFFFF).hashCode, style(0xFFFFFFFF).hashCode);
    expect(style(0xFFFFFFFF), isNot(style(0xFFFFFFFE)));
  });
}
