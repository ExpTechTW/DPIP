/// The air-temperature station layer.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/stations/weather_station_layer.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class TemperatureMapLayer
    extends
        WeatherStationLayer<WeatherSnapshot, WeatherObservation, WeatherTrend> {
  TemperatureMapLayer(super.repository);

  @override
  String get id => 'temperature';

  @override
  IconData get icon => Icons.thermostat_outlined;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerTemperature;

  @override
  String get unit => '°C';

  @override
  int get decimals => 1;

  @override
  double? valueOf(WeatherObservation observation) => observation.temperature;

  @override
  List<double?> trendOf(WeatherTrend trend) => trend.temperature;

  @override
  List<(double, String)> get colorStops => [
    (-20, '#4d4e51'.vision),
    (-10, '#0000ff'.vision),
    (0, '#308fff'.vision),
    (10, '#6fc1b2'.vision),
    (20, '#f6e78f'.vision),
    (30, '#ff4500'.vision),
    (40, '#81249D'.vision),
  ];
}
