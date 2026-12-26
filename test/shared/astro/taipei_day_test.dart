/// Where a Taipei day starts, on both sides of the two midnights.
library;

import 'package:dpip/shared/astro/taipei_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the day starts at 16:00 UTC of the date before', () {
    final start = DateTime.utc(2026, 2, 28, 16);
    expect(taipeiDayStart(DateTime.utc(2026, 2, 28, 16)), start);
    expect(taipeiDayStart(DateTime.utc(2026, 3, 1, 3)), start);
    expect(taipeiDayStart(DateTime.utc(2026, 3, 1, 15, 59, 59)), start);
  });

  test('16:00 UTC is already the next day', () {
    expect(
      taipeiDayStart(DateTime.utc(2026, 3, 1, 16)),
      DateTime.utc(2026, 3, 1, 16),
    );
  });
}
