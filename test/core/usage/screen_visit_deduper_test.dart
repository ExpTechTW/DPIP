/// Keeps the router's notifications from becoming a visit each.
///
/// The delegate notifies for rebuilds, redirects and resizes as well as for
/// navigation, and it keeps notifying while the user stays on the same screen —
/// so the thing that turns "what is on screen" into a screen visit is the
/// dedupe, not the notification.
library;

import 'package:dpip/core/usage/usage_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the first screen is admitted', () {
    expect(ScreenVisitDeduper().admit('home'), 'home');
  });

  test('re-notifications for the same screen are not visits', () {
    final visits = ScreenVisitDeduper()..admit('home');

    expect(visits.admit('home'), isNull);
    expect(visits.admit('home'), isNull);
  });

  test('arriving somewhere else is a visit', () {
    final visits = ScreenVisitDeduper()..admit('home');

    expect(visits.admit('more'), 'more');
    expect(visits.admit('more'), isNull);
  });

  test('coming back to a screen counts again', () {
    final visits = ScreenVisitDeduper()
      ..admit('home')
      ..admit('more');

    expect(visits.admit('home'), 'home');
  });

  test('a location with no name is not a visit, and forgets nothing', () {
    final visits = ScreenVisitDeduper()..admit('home');

    expect(visits.admit(null), isNull);
    expect(visits.admit(''), isNull);
    expect(
      visits.admit('home'),
      isNull,
      reason: 'an error page or dialog on top is not a new screen',
    );
  });
}
