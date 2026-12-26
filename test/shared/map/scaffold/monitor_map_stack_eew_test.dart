import 'package:dpip/shared/map/scaffold/monitor_map_stack.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('S-wave paint is TREM-Lite: red only for 警報 (alert), orange for 預警', () {
    final expression = eewSWaveColor;
    expect(expression.first, 'case');
    expect(expression[1], [
      '==',
      ['get', 'alert'],
      1,
    ], reason: 'the red branch must key on the alert flag');
    expect(expression[2], '#FF0000');
    expect(expression[3], '#FFAA00');
  });
}
