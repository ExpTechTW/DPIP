import 'package:dpip/core/settings/persisted.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:flutter/foundation.dart';

/// App-wide experimental feature settings, persisted via [SettingsStore].
///
/// Provided near the app root so any feature (e.g. the home weather backdrop)
/// can react to changes.
///
/// The Experimental features page is always reachable from More; [unlocked]
/// gates only the options that ask for it. It starts false and is turned on by
/// ten taps on the Developer page's version row.
class ExperimentalSettings extends ChangeNotifier {
  /// Loads persisted values from [settings].
  ExperimentalSettings(SettingsStore settings)
    : _settings = settings,
      _weatherMode = PersistedEnum(
        settings,
        key: SettingKeys.weatherMode,
        values: WeatherMode.values,
        fallback: WeatherMode.auto,
      ),
      _skyTimeMode = PersistedEnum(
        settings,
        key: SettingKeys.skyTimeMode,
        values: SkyTimeMode.values,
        fallback: SkyTimeMode.auto,
      );

  final SettingsStore _settings;
  final PersistedEnum<WeatherMode> _weatherMode;
  final PersistedEnum<SkyTimeMode> _skyTimeMode;

  /// Whether the hidden experimental options are unlocked. Defaults to false;
  /// see the class doc for how it flips.
  bool get unlocked =>
      _settings.getBool(SettingKeys.experimentalUnlocked) ?? false;

  /// Persists the unlock and notifies listeners (the Experimental features
  /// page lists its unlock-only options only after this).
  Future<void> unlock() async {
    await _settings.setBool(SettingKeys.experimentalUnlocked, true);
    notifyListeners();
  }

  /// Whether the Data tab lists the phone seismometer. **Off** by default: it
  /// is still experimental, and a phone's own reading is easy to mistake for
  /// an official intensity, so nobody meets it without asking for it.
  bool get seismometerEnabled =>
      _settings.getBool(SettingKeys.experimentalSeismometer) ?? false;

  /// Persists [value] and notifies listeners, so the Data tab adds or drops
  /// its entry at once.
  Future<void> setSeismometerEnabled(bool value) async {
    if (value == seismometerEnabled) return;
    await _settings.setBool(SettingKeys.experimentalSeismometer, value);
    notifyListeners();
  }

  /// Whether the LoRa mesh (Meshtastic) surfaces exist anywhere in the app.
  /// **Off** by default: the transport is still being stabilised, so the More
  /// entry, its route and the map layer appear only once someone has read the
  /// warning on the Experimental features page and turned this on.
  bool get meshtasticEnabled =>
      _settings.getBool(SettingKeys.experimentalMeshtastic) ?? false;

  /// Persists [value] and notifies listeners, so the More entry, the route
  /// gate and the map layer follow the switch at once.
  Future<void> setMeshtasticEnabled(bool value) async {
    if (value == meshtasticEnabled) return;
    await _settings.setBool(SettingKeys.experimentalMeshtastic, value);
    notifyListeners();
  }

  /// The forced weather-animation mode, or [WeatherMode.auto] to follow real
  /// conditions.
  WeatherMode get weatherMode => _weatherMode.value;

  set weatherMode(WeatherMode mode) {
    if (_weatherMode.set(mode)) notifyListeners();
  }

  /// The forced time of day for the backdrop, or [SkyTimeMode.auto] to follow
  /// the clock.
  SkyTimeMode get skyTimeMode => _skyTimeMode.value;

  set skyTimeMode(SkyTimeMode mode) {
    if (_skyTimeMode.set(mode)) notifyListeners();
  }
}
