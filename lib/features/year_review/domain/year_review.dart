/// What one year of this device's history adds up to, as the review shows it.
///
/// Everything here is already summed and formatted into plain values: the
/// presentation layer draws it and never touches a store, an API or a file.
/// The three sections are independent on purpose — each one is optional, so a
/// device with no background location and no saved township still gets a
/// review of the parts it does have, rather than an error screen.
library;

/// One year's review: the sections, any of which may be missing.
class YearReview {
  const YearReview({
    required this.year,
    this.usage,
    this.track,
    this.places,
    this.weather,
    this.quakes,
    this.nationwideQuakes,
  });

  final int year;

  /// App opens, foreground time and screen visits — null when the store holds
  /// nothing at all for this device yet.
  final UsageSummary? usage;

  /// Distance travelled and the extreme points — null when the native track
  /// holds no fix for the year (background location was never granted).
  final TrackSummary? track;

  /// The townships the year was spent in, from the same track — null for the
  /// same reason [track] is.
  final PlacesSummary? places;

  /// The weather at the user's own location — null until the recorder has seen
  /// a single observation.
  final WeatherYearSummary? weather;

  /// Felt earthquakes where the user lives — null when no location is known.
  final QuakeSummary? quakes;

  /// Earthquakes of magnitude 4.0 or more anywhere in the catalogue — null
  /// when the list could not be read in full. Unlike [quakes] this needs no
  /// location and no local history, so it is the one section a fresh install
  /// can still show.
  final NationwideQuakeSummary? nationwideQuakes;
}

/// The usage section: how often, how long, when and where.
class UsageSummary {
  const UsageSummary({
    required this.opens,
    required this.activeDays,
    required this.foregroundMinutes,
    required this.busiestHour,
    required this.hours,
    required this.screens,
    required this.recordingSince,
    required this.recorded,
  });

  /// Times the app came to the foreground.
  final int opens;

  /// Days with at least one open.
  final int activeDays;

  /// Whole minutes in the foreground, across the year.
  final int foregroundMinutes;

  /// The hour of the day (Taipei, 0–23) with the most opens.
  final int busiestHour;

  /// Opens per hour of the day, 00 first — the card draws these as 24 bars.
  final List<int> hours;

  /// The routes visited, most visited first, as `AppRoutes` names them.
  ///
  /// Names, not labels: the card maps the ones it has words for and drops the
  /// rest, because an identifier like `bugTracker` is not something to show a
  /// user and a guessed label for an old route is worse than no row.
  final List<String> screens;

  /// The first day this device started recording anything.
  final DateTime recordingSince;

  /// Whether this year itself has any row. False with a non-null summary means
  /// "recording began, but not in this year" — the empty state still has a date
  /// to show.
  final bool recorded;

  /// Whether there is anything to show: no opens, no time and no screens means
  /// the card shows its empty state instead of a row of zeroes.
  bool get isEmpty => opens == 0 && foregroundMinutes == 0 && screens.isEmpty;
}

/// One point on the track.
class TrackPoint {
  const TrackPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// One month's movement, coarse enough to be drawn on a picture people share.
class MonthPath {
  const MonthPath({
    required this.month,
    required this.km,
    required this.segments,
  });

  /// Taipei month, 1–12.
  final int month;

  /// The month's distance, by the same rules as [TrackSummary.totalKm].
  final double km;

  /// Unbroken lines, oldest first, as centres of the ~1 km cells passed
  /// through — never the fixes themselves. Each has at least two points.
  final List<List<TrackPoint>> segments;
}

/// The GPS section: how far, how widely, and how far out in each direction.
class TrackSummary {
  const TrackSummary({
    required this.totalKm,
    required this.distinctPlaces,
    required this.fixCount,
    required this.busiestMonth,
    this.lastMonth,
    this.northernmost,
    this.southernmost,
    this.easternmost,
    this.westernmost,
  });

  /// Distance walked/driven/ridden, in kilometres, between consecutive fixes
  /// that could plausibly belong to one another (GPS jumps are dropped).
  final double totalKm;

  /// Distinct cells of about 1 km (0.01° of latitude and longitude).
  final int distinctPlaces;

  /// Fixes the year holds.
  final int fixCount;

  /// Month (1–12) with the most distance.
  final int busiestMonth;

  /// The latest finished month of the year, or null when it holds no movement
  /// within Taiwan (or the year has no finished month yet).
  final MonthPath? lastMonth;

  final TrackPoint? northernmost;
  final TrackPoint? southernmost;
  final TrackPoint? easternmost;
  final TrackPoint? westernmost;
}

/// One township's share of the year, for the places card's top five.
class PlaceStay {
  const PlaceStay({
    required this.townCode,
    required this.cityName,
    required this.townName,
    required this.hours,
  });

  final String townCode;

  /// The city with its level, e.g. `臺北市`.
  final String cityName;

  /// The township with its level, e.g. `中正區`.
  final String townName;

  /// Hours spent there, from the track's own gaps between fixes.
  final double hours;
}

/// The places section: where the year was spent, and where it was slept.
class PlacesSummary {
  const PlacesSummary({
    required this.top,
    required this.townCount,
    required this.visitedTownCodes,
    this.overnightTown,
  });

  /// The five townships with the most time, most first.
  final List<PlaceStay> top;

  /// Distinct townships the year touched.
  final int townCount;

  /// Every township visited, for lighting up the map.
  final Set<String> visitedTownCodes;

  /// `cityName townName` of the township with the most small-hours time, or
  /// null when the year has no night-time record.
  final String? overnightTown;
}

/// A value with the day it happened on, as the weather card prints it.
class WeatherDayValue {
  const WeatherDayValue({required this.day, required this.value, this.town});

  /// A Taipei calendar day, midnight UTC as a place to keep it.
  final DateTime day;

  /// `cityName townName` of where it was observed, or null when this build's
  /// directory no longer knows the township.
  final String? town;
  final double value;
}

/// The weather section: the year at the user's own location.
class WeatherYearSummary {
  const WeatherYearSummary({
    required this.recordedDays,
    required this.recordingSince,
    this.hottest,
    this.coldest,
    this.wettest,
  });

  final WeatherDayValue? hottest;
  final WeatherDayValue? coldest;

  /// The day with the most rain in an hour, with that hour's millimetres.
  final WeatherDayValue? wettest;

  /// Days with at least one observation this year.
  final int recordedDays;

  /// The first day the store ever recorded anything.
  final DateTime recordingSince;

  /// Nothing recorded in this year itself: the card says since when.
  bool get isEmpty => recordedDays == 0;
}

/// The strongest earthquake this year, as the user's **city** felt it.
class QuakeHighlight {
  const QuakeHighlight({
    required this.id,
    required this.magnitude,
    required this.location,
    required this.time,
    required this.intensity,
  });

  final String id;
  final double magnitude;

  /// The report's own place text (`loc` on the wire), not a translation.
  final String location;

  /// Origin time, Unix milliseconds.
  final int time;

  /// The intensity the user's city felt, on the CWA 0–9 scale — **not** the
  /// report's nationwide maximum, which on a big event belongs to a place the
  /// user was not. Null when the per-level lists could not be read, and the
  /// chip for it is then hidden.
  final int? intensity;
}

/// The earthquake section: how many the user's city felt and the strongest.
class QuakeSummary {
  const QuakeSummary({
    required this.feltCount,
    required this.maxIntensity,
    required this.city,
    required this.monthly,
    this.distribution,
    this.strongest,
    this.latest,
  });

  /// Reports the city felt at intensity 1 or more.
  final int feltCount;

  /// The highest intensity the user's **city** felt, on the CWA 0–9 scale, or
  /// null when it could not be established.
  ///
  /// Never the report's own `intensity`: that is the nationwide maximum, so a
  /// city that shook at 3 would be labelled with the 6 a town across the island
  /// felt. Null means "unknown" — the card then shows no badge at all, which
  /// states less than a wrong number and lies about nothing.
  final int? maxIntensity;

  /// The city name the query was made for, e.g. `臺北市`.
  final String city;

  /// The strongest of them, or null when there were none (or when which one it
  /// was could not be established — it is chosen by the city's intensity).
  final QuakeHighlight? strongest;

  /// How many reports the city felt at each intensity (1–9), or null when a
  /// per-level request failed. Integrity over completeness: a distribution
  /// missing one level would understate exactly the level that failed.
  final Map<int, int>? distribution;

  /// Felt reports per month of the year, January first — always 12 entries.
  final List<int> monthly;

  /// The most recent felt report, with its city intensity when the level lists
  /// could say which one it was.
  final QuakeHighlight? latest;
}

/// One nationwide report, as the Taiwan-wide card prints it.
///
/// Unlike [QuakeHighlight.intensity], which is the user's city's, this
/// intensity is the report's own nationwide maximum — the right number for a
/// card that counts the whole island's earthquakes.
class NationwideQuakeHighlight {
  const NationwideQuakeHighlight({
    required this.id,
    required this.magnitude,
    required this.intensity,
    required this.location,
    required this.time,
  });

  final String id;
  final double magnitude;

  /// The report's nationwide maximum intensity, on the CWA 0–9 scale.
  final int intensity;

  /// The report's own place text (`loc` on the wire), not a translation.
  final String location;

  /// Origin time, Unix milliseconds.
  final int time;
}

/// The nationwide section: how many magnitude-4.0-or-larger earthquakes the
/// catalogue holds for the year, and the largest of them.
class NationwideQuakeSummary {
  const NationwideQuakeSummary({
    required this.count,
    required this.monthly,
    required this.points,
    this.countyIntensities,
    this.strongest,
  });

  /// Reports of magnitude 4.0 or more in the year.
  final int count;

  /// Those reports per month of the year, January first — always 12 entries.
  final List<int> monthly;

  /// The epicentres of those reports, oldest first, for the map's crosses.
  final List<NationwideQuakePoint> points;

  /// The strongest intensity each county felt in the year, from every report
  /// and not only the ones counted here, by full name (`臺北市`). A county that
  /// felt none is left out. Null when it could not be read for all of them: a
  /// map missing one county's colour would say that county felt nothing.
  final Map<String, int>? countyIntensities;

  /// The largest of them, or null when there were none.
  final NationwideQuakeHighlight? strongest;
}

/// One report's epicentre, as the nationwide map plots it.
class NationwideQuakePoint {
  const NationwideQuakePoint({
    required this.latitude,
    required this.longitude,
    required this.intensity,
  });

  final double latitude;
  final double longitude;

  /// The report's nationwide maximum intensity — the cross's size and colour.
  final int intensity;
}
