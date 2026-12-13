/// The sheet, the region bar, and the bottom nav all read these same
/// thresholds. A ramp that starts early, or a nav that is still on screen
/// after the sheet has committed, puts chrome on top of the weather.
library;

import 'package:dpip/features/home/presentation/home_chrome.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('weather stays hidden until the sheet is nearly full', () {
    expect(HomeChrome.weatherReveal(0.85), 0);
    expect(HomeChrome.weatherActive(0.85), isFalse);
    expect(HomeChrome.weatherReveal(0.925), closeTo(0.5, 0.001));
    expect(HomeChrome.weatherReveal(1), 1);
    expect(HomeChrome.weatherActive(0.86), isTrue);
    expect(HomeChrome.regionBlend(1), 1);
  });

  test(
    'the nav clears before the region bar, and the map dims only up to the sky',
    () {
      expect(HomeChrome.navDismiss(0.7), 0);
      expect(HomeChrome.navDismiss(0.8), closeTo(0.5, 0.001));
      expect(HomeChrome.navDismiss(1), 1);
      expect(HomeChrome.navDismiss(0), 0);
      expect(HomeChrome.mapDim(HomeSheetExtent.rest), 0);
      expect(HomeChrome.mapDim(0.85), 1);
      expect(HomeChrome.mapDim(1), 1);
      expect(HomeChrome.regionDismiss(0.93), 0);
      expect(HomeChrome.regionDismiss(0.965), closeTo(0.5, 0.001));
      expect(HomeChrome.regionDismiss(1), 1);
    },
  );

  // Whatever is keyed on this stops drawing the map. A threshold that is
  // generous by a pixel shows a pixel of whatever was under the map instead.
  group('sheetCovers', () {
    test('holds at the full detent', () {
      expect(HomeChrome.sheetCovers(HomeSheetExtent.max), isTrue);
    });

    test('absorbs the arithmetic of a fling, and nothing a screen can show', () {
      // A fling arrives as a sum of per-tick deltas and can rest an ulp short.
      expect(HomeChrome.sheetCovers(0.9999999999999998), isTrue);
      expect(HomeChrome.sheetCovers(1 - 1e-9), isTrue);
      // A hundredth of a physical pixel on a 4000 px tall panel is already
      // outside the slack — there is no visual tolerance in it at all.
      expect(HomeChrome.sheetCovers(1 - 0.01 / 4000), isFalse);
      // One physical pixel of a Pixel 9 (2424 px tall).
      expect(HomeChrome.sheetCovers(1 - 1 / 2424), isFalse);
    });

    test('is not the at-top snap tolerance', () {
      // `isAtTop` lets chrome flip 2 % early. 2 % of the screen is map.
      const nearlyThere = HomeSheetExtent.max - HomeSheetExtent.atTopEpsilon;
      expect(HomeSheetExtent.isAtTop(nearlyThere), isTrue);
      expect(HomeChrome.sheetCovers(nearlyThere), isFalse);
      expect(HomeChrome.sheetCovers(0.999), isFalse);
    });

    test('is false through the whole climb', () {
      for (final extent in [HomeSheetExtent.rest, 0.5, 0.85, 0.93, 0.99]) {
        expect(HomeChrome.sheetCovers(extent), isFalse, reason: '$extent');
      }
    });

    test('the map is restored at full blur and dim, not ramped back in', () {
      // The first uncovered extent already asks for the peak: the strip of map
      // that appears above the sheet is dimmed like the rest always was.
      expect(HomeChrome.mapDim(0.999), 1);
    });
  });
}
