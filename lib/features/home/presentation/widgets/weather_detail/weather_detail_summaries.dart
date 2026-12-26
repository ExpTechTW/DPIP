import 'package:astro/astro.dart';
import 'package:dpip/features/weather/domain/forecast/weather_forecast.dart';

/// The 24-hour forecast in one pass: the current point, the ranges and the
/// peaks that several tiles show.
class HomeForecastSummary {
  const HomeForecastSummary({
    required this.current,
    required this.minTemp,
    required this.maxTemp,
    required this.minApparent,
    required this.maxApparent,
    required this.minHumidity,
    required this.maxHumidity,
    required this.avgHumidity,
    required this.maxPop,
    required this.peakPopTime,
    required this.peakWind,
    required this.peakWindTime,
  });

  final WeatherForecastPoint current;
  final double minTemp;
  final double maxTemp;
  final double minApparent;
  final double maxApparent;
  final int minHumidity;
  final int maxHumidity;
  final int avgHumidity;
  final int maxPop;
  final String peakPopTime;
  final ForecastWind peakWind;
  final String peakWindTime;
}

/// What the tiles take from the station's 24-hour observation series.
class HomeTrendSummary {
  const HomeTrendSummary({
    required this.latestPressure,
    required this.pressureDelta3h,
    required this.minPressure24h,
    required this.maxPressure24h,
    required this.latestWindBearingDegrees,
  });

  final double? latestPressure;
  final double? pressureDelta3h;
  final double? minPressure24h;
  final double? maxPressure24h;
  final double? latestWindBearingDegrees;
}

/// Sun, moon, tide and calendar values that hold for one Taipei day.
class HomeDailyAstroBundle {
  const HomeDailyAstroBundle({
    required this.sunEvents,
    required this.sunAltitudesDeg,
    required this.moonRiseSet,
    required this.nextFullMoon,
    required this.nextNewMoon,
    required this.lunarDate,
    required this.nextSolarTerm,
    required this.nextSolarTermAt,
    required this.tideExtremes,
    required this.tideCurveMetres,
  });

  final SunEvents sunEvents;
  final List<double> sunAltitudesDeg;
  final MoonRiseSet moonRiseSet;
  final DateTime nextFullMoon;
  final DateTime nextNewMoon;
  final LunisolarDate lunarDate;
  final SolarTerm nextSolarTerm;
  final DateTime nextSolarTermAt;
  final List<TidalExtreme> tideExtremes;
  final List<double> tideCurveMetres;
}

/// Sun, moon and tide at the current minute.
class HomeMinuteAstroSnapshot {
  const HomeMinuteAstroSnapshot({
    required this.taipeiHourFraction,
    required this.sunLook,
    required this.moonPhase,
    required this.moonAboveHorizon,
    required this.tideNow,
  });

  final double taipeiHourFraction;
  final Horizontal sunLook;
  final MoonPhase moonPhase;
  final bool moonAboveHorizon;
  final TidalForcing tideNow;
}
