/// The model runtime's semantics on a hand-built ONNX file, so they are held
/// in CI without the real 4.8 MB model (the golden test holds that one).
///
/// What is pinned is what a port gets subtly wrong:
/// - `BRANCH_LT` and `BRANCH_LEQ` differ exactly at the threshold;
/// - a tree ensemble adds its base value after the trees, in f32;
/// - a batch that shares a column (every township shares the quake) lands on
///   the same leaves as rows scored one at a time;
/// - Min and Max propagate NaN, and Log is the correctly rounded f32 log;
/// - a graph this runtime does not implement exactly is refused, not guessed.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dpip/features/earthquake/domain/ml/ml_f32.dart';
import 'package:dpip/features/earthquake/domain/ml/ml_intensity_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'onnx_fixture.dart';

Float32List _rows(List<(double m, double dist)> rows) {
  final out = Float32List(rows.length * mlFeatureCount);
  for (var r = 0; r < rows.length; r++) {
    out[r * mlFeatureCount] = rows[r].$1;
    out[r * mlFeatureCount + 2] = rows[r].$2;
  }
  return out;
}

void main() {
  test('BRANCH_LT and BRANCH_LEQ split differently at the threshold', () {
    final model = MlIntensityModel.parse(testModel());
    // dist exactly 10: `< 10` is false → 2; M exactly 5: `<= 5` is true, and
    // dist 10 <= 50 → 0.125. Sum 2.125, base last → 2.375, + 0.1 in f32.
    final prediction = model.predict(_rows([(5, 10)]), 1);

    expect(prediction.pga[0], fround(fround(2.125 + 0.25) + fround(0.1)));
  });

  test('a batch sharing a column lands where each row does alone', () {
    final model = MlIntensityModel.parse(testModel());
    final rows = [(5.0, 3.0), (5.0, 10.0), (5.0, 60.0), (5.0, 9.99)];
    final batch = model.predict(_rows(rows), rows.length);

    for (var r = 0; r < rows.length; r++) {
      final alone = model.predict(_rows([rows[r]]), 1);
      expect(batch.pga[r], alone.pga[0], reason: 'row $r');
    }
    expect(batch.pga[0], isNot(batch.pga[2]), reason: 'the rows do differ');
  });

  test('rows that differ in a shared-looking column still split', () {
    final model = MlIntensityModel.parse(testModel());
    final batch = model.predict(_rows([(4, 3), (6, 3)]), 2);

    // M 4 → 1 + 0.125; M 6 → 1 + 4.
    expect(batch.pga[0], fround(fround(1.125 + 0.25) + fround(0.1)));
    expect(batch.pga[1], fround(fround(5 + 0.25) + fround(0.1)));
  });

  test('Gather and Exp read the feature column through MLAS exp', () {
    final model = MlIntensityModel.parse(testModel());
    final prediction = model.predict(_rows([(2, 0)]), 1);

    expect(prediction.pgv[0], mlasExp(2));
  });

  test('Sub, Min, Max and Log run as onnxruntime defines them', () {
    // PGA = Log(dist), PGV = Min(M - 6, 0); the second graph has
    // PGA = Max(M - 6, 0), PGV = Min(dist, M).
    Uint8List graph(List<List<int>> nodes) => onnxModel([
      onnxNode(
        'Gather',
        ['features', 'i0'],
        'M',
        attrs: [onnxAttr('axis', i: 1)],
      ),
      onnxNode(
        'Gather',
        ['features', 'i2'],
        'D',
        attrs: [onnxAttr('axis', i: 1)],
      ),
      onnxNode('Sub', ['M', 'six'], 'S'),
      ...nodes,
      onnxFloatConst('six', 6),
      onnxFloatConst('zero', 0),
      onnxIntConst('i0', 0),
      onnxIntConst('i2', 2),
      onnxInput('features'),
    ]);
    final a = MlIntensityModel.parse(
      graph([
        onnxNode('Log', ['D'], 'PGA'),
        onnxNode('Min', ['S', 'zero'], 'PGV'),
      ]),
    );
    final b = MlIntensityModel.parse(
      graph([
        onnxNode('Max', ['S', 'zero'], 'PGA'),
        onnxNode('Min', ['D', 'M'], 'PGV'),
      ]),
    );
    final rows = _rows([(4, 10), (7, 0), (double.nan, 3), (5, double.nan)]);
    final pa = a.predict(rows, 4);
    final pb = b.predict(rows, 4);

    expect(pa.pga[0], fround(math.log(10)));
    expect(pa.pga[1], double.negativeInfinity);
    expect(pa.pgv.sublist(0, 2), [-2, 0]);
    expect(pa.pgv[2].isNaN, isTrue, reason: 'NaN propagates through Sub/Min');
    expect(pb.pga.sublist(0, 2), [0, 1]);
    expect(pb.pga[2].isNaN, isTrue, reason: 'Max(NaN, 0) is NaN');
    expect(pb.pgv.sublist(0, 2), [4, 0]);
    expect(pb.pgv[2].isNaN, isTrue, reason: 'Min(3, NaN) is NaN');
    expect(pb.pgv[3].isNaN, isTrue, reason: 'Min(NaN, 5) is NaN');
  });

  test('levels follow CWA\'s rule: PGA below 5弱, then PGV, never below 4', () {
    expect(mlLevel(0.79, 0.69), 0);
    expect(mlLevel(0.8, 0), 1, reason: 'reached at the bound');
    expect(mlLevel(2.5, 50), 2, reason: 'below 5弱 PGV is not read');
    expect(mlLevel(79.9, 100), 4, reason: 'below 5弱 PGV is not read');
    expect(mlLevel(80, 1), 4, reason: 'PGV that low still gives 4');
    expect(mlLevel(80, 14.9), 4);
    expect(mlLevel(80, 15), 5);
    expect(mlLevel(900, 29.9), 5, reason: 'PGA at 7 does not lift it');
    expect(mlLevel(139, 49.9), 6);
    expect(mlLevel(300, 79.9), 7);
    expect(mlLevel(300, 80), 8);
    expect(mlLevel(300, 140), 9);
    expect(mlLevel(double.nan, 50), 0, reason: 'NaN reaches no bound');
    expect(mlLevel(100, double.nan), 4);
  });

  test('levels are mlLevel of what predict gives, row by row', () {
    // PGA = exp(M), PGV = exp(dist), and a shared column between the two.
    final model = MlIntensityModel.parse(
      onnxModel([
        for (final (index, name) in const [('i0', 'M'), ('i2', 'D')])
          onnxNode(
            'Gather',
            ['features', index],
            name,
            attrs: [onnxAttr('axis', i: 1)],
          ),
        onnxNode('Mul', ['M', 'zero'], 'Z'),
        onnxNode('Add', ['M', 'Z'], 'A'),
        onnxNode('Add', ['D', 'Z'], 'V'),
        onnxNode('Exp', ['A'], 'PGA'),
        onnxNode('Exp', ['V'], 'PGV'),
        onnxFloatConst('zero', 0),
        onnxIntConst('i0', 0),
        onnxIntConst('i2', 2),
        onnxInput('features'),
      ]),
    );
    List<int> levelsOf(List<(double, double)> rows) {
      final features = _rows(rows);
      final prediction = model.predict(features, rows.length);
      final levels = model.levels(features, rows.length);
      expect(levels, [
        for (var r = 0; r < rows.length; r++)
          mlLevel(prediction.pga[r], prediction.pgv[r]),
      ]);
      return levels;
    }

    final around80 = math.log(80);
    final values = [
      for (var v = -2.0; v <= 7; v += 0.5) v,
      around80 - 1e-5,
      around80 + 1e-5,
      double.nan,
    ];
    final mixed = levelsOf([
      for (final pga in values)
        for (final pgv in values) (pga, pgv),
    ]);
    expect(mixed.toSet(), {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
    // Every row below 80 gal, every row above it, and no row at all.
    expect(levelsOf([(0, 7), (4, 7)]), [1, 4]);
    expect(levelsOf([(6, 7), (6, 0)]), [9, 4]);
    expect(levelsOf([]), isEmpty);
  });

  test('each class counts the bounds reached', () {
    expect(mlPgaClass(0.79), 0);
    expect(mlPgaClass(80), 5);
    expect(mlPgaClass(800), 9);
    expect(mlPgvClass(0.2), 1);
    expect(mlPgvClass(15), 5);
    expect(mlPgvClass(139.9), 8);
  });

  test('a mode, op or tree shape it does not implement is refused', () {
    expect(
      () => MlIntensityModel.parse(testModel(firstMode: 'BRANCH_GT')),
      throwsFormatException,
    );
    expect(
      () => MlIntensityModel.parse(
        testModel(
          extra: [
            onnxNode('Sigmoid', ['PGA'], 'S'),
          ],
        ),
      ),
      throwsFormatException,
    );
    expect(
      () =>
          MlIntensityModel.parse(Uint8List.fromList(onnxString(1, 'no graph'))),
      throwsFormatException,
    );
  });
}
