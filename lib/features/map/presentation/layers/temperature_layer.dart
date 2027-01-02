/// The air-temperature station layer.
library;

import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/features/map/presentation/layers/weather_station_layer.dart';
import 'package:dpip/features/map/presentation/widgets/station_sheet.dart';
import 'package:dpip/features/weather/domain/weather_snapshot.dart';
import 'package:dpip/features/weather/domain/weather_trend.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:material_ui/material_ui.dart';

class TemperatureMapLayer
    extends
        WeatherStationLayer<WeatherSnapshot, WeatherObservation, WeatherTrend> {
  TemperatureMapLayer(super.repository);

  /// Reference guides this chart **temporarily adopts** from CWA's public
  /// cold-air guidance for Taipei station: cold wave at ≤10 °C, strong
  /// continental cold air mass at >10 °C to ≤12 °C, and continental cold air
  /// mass at >12 °C to ≤14 °C (CNA 2026-01-02, citing CWA; rounded to whole
  /// degrees). Public material has not been uniform — CNA 2022-12-14 notes a
  /// change to rounding — so these are the app's comparison guides, not a
  /// claim that 10.4/12.4/14.4 are CWA's sole official cut-offs.
  ///
  /// The guides sit at the inclusive upper limits of 0.1 °C readings that
  /// round to those whole degrees: 10.4/12.4/14.4 rather than 10/12/14. The
  /// classification is keyed to Taipei station's **daily minimum** temperature,
  /// not another station's reading or a single hourly sample. The trend chart
  /// plots hourly temperatures, so a curve crossing a line is for comparison
  /// only and does not mean the day reached that class.
  static const String taipeiStationId = '466920';
  static const double coldWaveThresholdC = 10.4;
  static const double strongContinentalColdAirMassThresholdC = 12.4;
  static const double continentalColdAirMassThresholdC = 14.4;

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
  List<TrendReferenceLine> referenceLines(BuildContext context, String id) {
    if (id != taipeiStationId) return const [];
    final l10n = AppLocalizations.of(context);
    // Ordered from the mildest class to the coldest: continental cold air
    // mass → strong continental cold air mass → cold wave.
    return [
      _threshold(
        continentalColdAirMassThresholdC,
        l10n.chartContinentalColdAirMassThreshold(
          continentalColdAirMassThresholdC.toStringAsFixed(1),
        ),
      ),
      _threshold(
        strongContinentalColdAirMassThresholdC,
        l10n.chartStrongContinentalColdAirMassThreshold(
          strongContinentalColdAirMassThresholdC.toStringAsFixed(1),
        ),
      ),
      _threshold(
        coldWaveThresholdC,
        l10n.chartColdWaveThreshold(coldWaveThresholdC.toStringAsFixed(1)),
      ),
    ];
  }

  @override
  String? referenceLineNote(BuildContext context, String id) {
    if (id != taipeiStationId) return null;
    return AppLocalizations.of(context).chartTemperatureThresholdNote;
  }

  /// A guide line coloured from the temperature ramp itself, so the chart and
  /// the map legend read the same colour at the same temperature.
  TrendReferenceLine _threshold(double value, String label) =>
      TrendReferenceLine(
        value: value,
        label: label,
        color: rampColor(colorStops, value),
      );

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
