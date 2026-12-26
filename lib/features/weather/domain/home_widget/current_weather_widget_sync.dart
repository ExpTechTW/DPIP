/// Synchronization contract for the selected region's current-weather Widget.
library;

import 'package:dpip/features/weather/domain/observation/weather_realtime.dart';

/// Publishes or clears the current-weather Widget state.
abstract interface class CurrentWeatherWidgetSync {
  /// Publishes [weather] for the selected [regionCode] when it is valid.
  /// Returns whether the native writer accepted delivery. A future selection
  /// can retry an unavailable clock or writer with a new observation.
  Future<bool> publish({
    required String regionCode,
    required WeatherRealtime weather,
    bool Function()? isCurrent,
  });

  /// Clears the current-weather Widget state.
  Future<void> clear();
}
