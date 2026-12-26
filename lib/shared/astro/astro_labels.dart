/// The words for what the astronomy engine works out: the solar terms, the
/// phases of the moon and of the tide, and the compass points.
library;

import 'package:astro/astro.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

/// The sixteen compass points, in the order of `compassIndex`.
const List<String> compassPoints = [
  'N',
  'NNE',
  'NE',
  'ENE',
  'E',
  'ESE',
  'SE',
  'SSE',
  'S',
  'SSW',
  'SW',
  'WSW',
  'W',
  'WNW',
  'NW',
  'NNW',
];

/// The localised name of a solar term.
String solarTermName(AppLocalizations l10n, SolarTerm term) => switch (term) {
  SolarTerm.vernalEquinox => l10n.solarTermVernalEquinox,
  SolarTerm.pureBrightness => l10n.solarTermPureBrightness,
  SolarTerm.grainRain => l10n.solarTermGrainRain,
  SolarTerm.startOfSummer => l10n.solarTermStartOfSummer,
  SolarTerm.grainFull => l10n.solarTermGrainFull,
  SolarTerm.grainInEar => l10n.solarTermGrainInEar,
  SolarTerm.summerSolstice => l10n.solarTermSummerSolstice,
  SolarTerm.minorHeat => l10n.solarTermMinorHeat,
  SolarTerm.majorHeat => l10n.solarTermMajorHeat,
  SolarTerm.startOfAutumn => l10n.solarTermStartOfAutumn,
  SolarTerm.endOfHeat => l10n.solarTermEndOfHeat,
  SolarTerm.whiteDew => l10n.solarTermWhiteDew,
  SolarTerm.autumnalEquinox => l10n.solarTermAutumnalEquinox,
  SolarTerm.coldDew => l10n.solarTermColdDew,
  SolarTerm.frostDescent => l10n.solarTermFrostDescent,
  SolarTerm.startOfWinter => l10n.solarTermStartOfWinter,
  SolarTerm.minorSnow => l10n.solarTermMinorSnow,
  SolarTerm.majorSnow => l10n.solarTermMajorSnow,
  SolarTerm.winterSolstice => l10n.solarTermWinterSolstice,
  SolarTerm.minorCold => l10n.solarTermMinorCold,
  SolarTerm.majorCold => l10n.solarTermMajorCold,
  SolarTerm.startOfSpring => l10n.solarTermStartOfSpring,
  SolarTerm.rainWater => l10n.solarTermRainWater,
  SolarTerm.awakeningOfInsects => l10n.solarTermAwakeningOfInsects,
};

/// The localised name of a phase of the moon.
String moonPhaseName(AppLocalizations l10n, MoonPhaseName name) =>
    switch (name) {
      MoonPhaseName.newMoon => l10n.moonPhaseNew,
      MoonPhaseName.waxingCrescent => l10n.moonPhaseWaxingCrescent,
      MoonPhaseName.firstQuarter => l10n.moonPhaseFirstQuarter,
      MoonPhaseName.waxingGibbous => l10n.moonPhaseWaxingGibbous,
      MoonPhaseName.fullMoon => l10n.moonPhaseFull,
      MoonPhaseName.waningGibbous => l10n.moonPhaseWaningGibbous,
      MoonPhaseName.lastQuarter => l10n.moonPhaseLastQuarter,
      MoonPhaseName.waningCrescent => l10n.moonPhaseWaningCrescent,
    };

/// The localised name of a phase of the tide.
String tidePhaseName(AppLocalizations l10n, TidePhase phase) => switch (phase) {
  TidePhase.spring => l10n.tideSpring,
  TidePhase.middling => l10n.tideMiddling,
  TidePhase.neap => l10n.tideNeap,
};
