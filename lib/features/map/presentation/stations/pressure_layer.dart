/// The station-pressure layer.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/stations/weather_station_layer.dart';
import 'package:dpip/features/weather/domain/observation/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/observation/weather_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class PressureMapLayer
    extends
        WeatherStationLayer<WeatherSnapshot, WeatherObservation, WeatherTrend> {
  PressureMapLayer(super.repository);

  @override
  String get id => 'pressure';

  @override
  IconData get icon => Icons.compress;

  @override
  String label(BuildContext context) =>
      AppLocalizations.of(context).mapLayerPressure;

  @override
  String get unit => 'hPa';

  @override
  int get decimals => 0;

  @override
  double? valueOf(WeatherObservation observation) => observation.pressure;

  @override
  List<double?> trendOf(WeatherTrend trend) => trend.pressure;

  @override
  List<(double, String)> get colorStops => [
    (640, '#4575B4'.vision),
    (740, '#ABD9E9'.vision),
    (840, '#FFFFBF'.vision),
    (940, '#FDAE61'.vision),
    (1040, '#D73027'.vision),
  ];
}
