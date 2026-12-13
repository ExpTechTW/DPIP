/// Debug counter for the card rain and the glass droplets.
///
/// Both tickers report their steps here, so a widget test can say what a
/// frame did. Neither effect rasterizes a picture to feed itself any more —
/// the glass is one filter pass, the card a film shader and sprites — so the
/// raster helpers and raster counters that lived here went with their last
/// caller.
library;

import 'package:flutter/foundation.dart';

/// Steps the card-rain and glass tickers have taken: one per card tick that
/// moved the water, one per quantum of the glass clock.
@visibleForTesting
int debugWeatherSolverSteps = 0;

/// Zeroes the counter. Tests call this after the shaders have loaded.
@visibleForTesting
void debugResetWeatherRasterCounts() {
  debugWeatherSolverSteps = 0;
}

/// Counts [n] steps. The widgets call this; the counter itself stays visible
/// to tests only.
void noteWeatherSolverSteps(int n) {
  debugWeatherSolverSteps += n;
}
