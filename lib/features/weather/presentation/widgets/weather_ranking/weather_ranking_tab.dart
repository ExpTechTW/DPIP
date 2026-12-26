/// The tabs of the weather ranking page and what each stands for: its label,
/// icon, deep-link value and map layer.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Which metric tab to open (from the Data hub deep-link `?tab=`).
///
/// - [temperature] ranks the reading itself or, through [TempRankMetric], one
///   of the day's recorded extremes (`hi` / `lo` / `hi−lo`) with occurrence
///   times (`hit` / `lot`). The standalone daily-extremes tab was folded in
///   here: two tabs over the same field made it look as though only
///   temperature had extremes.
/// - Other tabs cover rain / wind / gust / humidity / pressure.
enum WeatherRankingTab {
  rain,
  temperature,
  wind,
  gust,
  humidity,
  pressure;

  static WeatherRankingTab parse(String? raw) => switch (raw) {
    'temperature' ||
    'temp' ||
    'tempExtremes' ||
    'extremes' ||
    'tempHigh' ||
    'high' ||
    'tempLow' ||
    'low' ||
    'range' => WeatherRankingTab.temperature,
    'wind' => WeatherRankingTab.wind,
    'gust' => WeatherRankingTab.gust,
    'pressure' || 'pres' => WeatherRankingTab.pressure,
    'humidity' || 'rh' => WeatherRankingTab.humidity,
    _ => WeatherRankingTab.rain,
  };

  /// Deep-link query value (`?tab=`).
  String get query => name;

  String label(AppLocalizations l10n) => switch (this) {
    WeatherRankingTab.rain => l10n.mapLayerRain,
    WeatherRankingTab.temperature => l10n.mapLayerTemperature,
    WeatherRankingTab.wind => l10n.weatherRankingWind,
    WeatherRankingTab.gust => l10n.weatherRankingGust,
    WeatherRankingTab.humidity => l10n.mapLayerHumidity,
    WeatherRankingTab.pressure => l10n.mapLayerPressure,
  };

  IconData get icon => switch (this) {
    WeatherRankingTab.rain => Icons.umbrella_outlined,
    WeatherRankingTab.temperature => Icons.thermostat_outlined,
    WeatherRankingTab.wind => Icons.air_outlined,
    WeatherRankingTab.gust => Icons.storm_outlined,
    WeatherRankingTab.humidity => Icons.water_drop_outlined,
    WeatherRankingTab.pressure => Icons.speed_outlined,
  };

  /// Map layer to open when a ranked station is tapped (`MapLayer.id`).
  /// Gust has no dedicated layer — land on wind.
  String get mapLayerId => switch (this) {
    WeatherRankingTab.rain => 'rain',
    WeatherRankingTab.temperature => 'temperature',
    WeatherRankingTab.wind || WeatherRankingTab.gust => 'wind',
    WeatherRankingTab.humidity => 'humidity',
    WeatherRankingTab.pressure => 'pressure',
  };
}
