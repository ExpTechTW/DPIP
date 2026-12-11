import 'dart:math' as math;

/// Where the sun is, and when it rises and sets, for a point on the ground.
///
/// The reference engine has no ephemeris — its sky is a ring of authored keyframes.
/// But the ring still has to be *anchored* to the real day, or dawn keyframes
/// land at the wrong hour and drift by hours across the seasons. In Taiwan
/// daylight runs from about 10h35m in December to 13h40m in June, so anchoring
/// to fixed clock times would be visibly wrong twice a year.
///
/// So this computes the real sunrise and sunset, and the keyframe ring is
/// stretched between them (see `keyframePosition` in `sky_keyframe.dart`).

/// [elevation] is radians above the horizon (negative at night); [azimuth] is
/// radians clockwise from true north.
typedef SolarPosition = ({double elevation, double azimuth});

/// Taiwan's approximate geographic centre — the fallback when no device
/// location is available. The sun's position varies by well under a degree
/// across the island, so this is visually exact for the whole country.
const double kTaiwanLatitude = 23.75;
const double kTaiwanLongitude = 121.0;

const double _deg = math.pi / 180.0;

/// Days since the J2000.0 epoch (2000-01-01 12:00 UTC).
double _julianDays(DateTime utc) =>
    utc.millisecondsSinceEpoch / 86400000.0 - 10957.5;

/// The sun's apparent position at [utc], by a low-precision algorithm
/// (accurate to ~0.01°, far beyond what a backdrop needs).
SolarPosition solarPosition(
  DateTime utc, {
  double latitude = kTaiwanLatitude,
  double longitude = kTaiwanLongitude,
}) {
  final n = _julianDays(utc);

  final meanLongitude = (280.460 + 0.9856474 * n) % 360.0;
  final meanAnomaly = ((357.528 + 0.9856003 * n) % 360.0) * _deg;

  // Equation of centre → apparent ecliptic longitude.
  final eclipticLongitude =
      (meanLongitude +
          1.915 * math.sin(meanAnomaly) +
          0.020 * math.sin(2 * meanAnomaly)) *
      _deg;

  final obliquity = (23.439 - 0.0000004 * n) * _deg;
  final sinEcl = math.sin(eclipticLongitude);
  final rightAscension = math.atan2(
    math.cos(obliquity) * sinEcl,
    math.cos(eclipticLongitude),
  );
  final sinDecl = math.sin(obliquity) * sinEcl;
  final cosDecl = math.sqrt(math.max(0.0, 1.0 - sinDecl * sinDecl));

  final gmstHours = (18.697374558 + 24.06570982441908 * n) % 24.0;
  final hourAngle = (gmstHours * 15.0 + longitude) * _deg - rightAscension;

  final lat = latitude * _deg;
  final sinLat = math.sin(lat);
  final cosLat = math.cos(lat);
  final cosH = math.cos(hourAngle);
  final sinElevation = sinLat * sinDecl + cosLat * cosDecl * cosH;

  return (
    elevation: math.asin(sinElevation.clamp(-1.0, 1.0)),
    azimuth:
        math.atan2(
          -math.sin(hourAngle) * cosDecl,
          sinDecl * cosLat - sinLat * cosDecl * cosH,
        ) %
        (2 * math.pi),
  );
}

/// Sunrise and sunset for the calendar day of [utc], in local decimal hours
/// at [utcOffsetHours].
///
/// Solved from the hour angle at which the sun's centre reaches −0.833°
/// (the standard refraction-and-radius allowance), so it matches published
/// almanac times rather than geometric horizon crossing.
({double sunrise, double sunset}) sunTimes(
  DateTime utc, {
  double latitude = kTaiwanLatitude,
  double longitude = kTaiwanLongitude,
  double utcOffsetHours = 8,
}) {
  // One-entry memo, keyed to the minute. Every caller feeds this "now" —
  // `isNightAt(AppTime.utc)` from a header that rebuilds at frame rate while
  // the sheet drags, the forecast strip's glyphs, the backdrop's day anchor —
  // and the ephemeris below is ~15 trig calls that move the answer by well
  // under a tenth of a second across a minute (the sun's declination shifts
  // ~0.0003° in that time). The minute is the UTC one, so the key is a plain
  // integer division with no `DateTime` built for it.
  final minute = utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
  final cached = _sunTimesMemo;
  if (cached != null &&
      cached.minute == minute &&
      cached.latitude == latitude &&
      cached.longitude == longitude &&
      cached.utcOffsetHours == utcOffsetHours) {
    return cached.times;
  }
  final times = _sunTimes(
    utc,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );
  _sunTimesMemo = (
    minute: minute,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
    times: times,
  );
  return times;
}

/// [sunTimes]'s memo — see the note at the top of that function.
({
  int minute,
  double latitude,
  double longitude,
  double utcOffsetHours,
  ({double sunrise, double sunset}) times,
})?
_sunTimesMemo;

/// The ephemeris behind [sunTimes], unmemoised.
({double sunrise, double sunset}) _sunTimes(
  DateTime utc, {
  required double latitude,
  required double longitude,
  required double utcOffsetHours,
}) {
  final n = _julianDays(utc);

  final meanLongitude = (280.460 + 0.9856474 * n) % 360.0;
  final meanAnomaly = ((357.528 + 0.9856003 * n) % 360.0) * _deg;
  final eclipticLongitude =
      (meanLongitude +
          1.915 * math.sin(meanAnomaly) +
          0.020 * math.sin(2 * meanAnomaly)) *
      _deg;
  final obliquity = (23.439 - 0.0000004 * n) * _deg;
  final sinEcl = math.sin(eclipticLongitude);
  final sinDecl = math.sin(obliquity) * sinEcl;
  final cosDecl = math.sqrt(math.max(0.0, 1.0 - sinDecl * sinDecl));

  final lat = latitude * _deg;
  const sinAltitude = -0.014538080503179725; // sin(-0.833 * pi / 180)

  final cosHourAngle =
      (sinAltitude - math.sin(lat) * sinDecl) / (math.cos(lat) * cosDecl);

  // Polar day or night — no crossing exists.
  if (cosHourAngle <= -1) return (sunrise: 0.0, sunset: 24.0);
  if (cosHourAngle >= 1) return (sunrise: 12.0, sunset: 12.0);

  final hourAngle = math.acos(cosHourAngle) / _deg / 15.0; // hours

  // Equation of time, from the difference between mean and apparent sun.
  final rightAscension = math.atan2(
    math.cos(obliquity) * sinEcl,
    math.cos(eclipticLongitude),
  );
  var eot = (meanLongitude * _deg - rightAscension) / _deg / 15.0;
  // Unwrap: the difference must stay within a few minutes of zero.
  eot = (eot + 12.0) % 24.0 - 12.0;

  final solarNoon = 12.0 - longitude / 15.0 + utcOffsetHours - eot;

  return (sunrise: solarNoon - hourAngle, sunset: solarNoon + hourAngle);
}

/// Whether the sun is below the horizon at [localHour] on the day of [utcDay].
///
/// This is what decides between the day and the night form of a weather glyph
/// — a clear 02:00 must show a moon, not a sun. It uses the same
/// refraction-corrected [sunTimes] as the backdrop, so the icon and the sky
/// behind it flip at the same minute instead of a few minutes apart.
///
/// Takes a bare local hour because that is all an hourly forecast carries (its
/// points are `"HH:00"` labels with no date). The day only sets the season, and
/// sunrise moves by about a minute a day, so a chip that actually belongs to
/// tomorrow is still resolved correctly.
bool isNightHour(
  double localHour, {
  required DateTime utcDay,
  double latitude = kTaiwanLatitude,
  double longitude = kTaiwanLongitude,
  double utcOffsetHours = 8,
}) {
  final times = sunTimes(
    utcDay,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );
  return localHour < times.sunrise || localHour >= times.sunset;
}

/// Whether the sun is below the horizon at the instant [utc].
///
/// Sunrise and sunset are fixed for the local calendar day and rounded to the
/// same whole-second precision used by the Widget snapshot contract. The
/// rounded sunrise second is daytime; the rounded sunset second is nighttime.
bool isNightAt(
  DateTime utc, {
  double latitude = kTaiwanLatitude,
  double longitude = kTaiwanLongitude,
  double utcOffsetHours = 8,
}) {
  final instant = utc.toUtc();

  final offset = Duration(minutes: (utcOffsetHours * 60).round());

  final local = instant.add(offset);
  final times = _sunSecondsForLocalDay(
    local,
    offset,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );

  return _isNightAtLocalSecond(local, times);
}

bool _isNightAtLocalSecond(DateTime local, ({int sunrise, int sunset}) times) {
  final localSeconds = local.hour * 3600 + local.minute * 60 + local.second;

  return localSeconds < times.sunrise || localSeconds >= times.sunset;
}

DateTime _localSecondToUtc(DateTime localDay, int second, Duration offset) {
  final localMidnight = DateTime.utc(
    localDay.year,
    localDay.month,
    localDay.day,
  );

  return localMidnight.add(Duration(seconds: second)).subtract(offset);
}

DateTime _localDayAnchorUtc(DateTime localDay, Duration offset) {
  final localNoon = DateTime.utc(
    localDay.year,
    localDay.month,
    localDay.day,
    12,
  );

  return localNoon.subtract(offset);
}

({int sunrise, int sunset}) _sunSecondsForLocalDay(
  DateTime localDay,
  Duration offset, {
  required double latitude,
  required double longitude,
  required double utcOffsetHours,
}) {
  final times = sunTimes(
    _localDayAnchorUtc(localDay, offset),
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );

  return (
    sunrise: (times.sunrise * Duration.secondsPerHour).round(),
    sunset: (times.sunset * Duration.secondsPerHour).round(),
  );
}

/// Returns the next sunrise or sunset after the whole second containing [utc].
///
/// This uses the same local-day anchor and second rounding as [isNightAt], so
/// the two exact-instant APIs agree at sunrise and sunset boundaries.
DateTime nextDayNightTransitionAt(
  DateTime utc, {
  double latitude = kTaiwanLatitude,
  double longitude = kTaiwanLongitude,
  double utcOffsetHours = 8,
}) {
  final instant = utc.toUtc();

  final offset = Duration(minutes: (utcOffsetHours * 60).round());

  final localNow = instant.add(offset);
  final today = _sunSecondsForLocalDay(
    localNow,
    offset,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );

  final localSeconds =
      localNow.hour * 3600 + localNow.minute * 60 + localNow.second;

  if (localSeconds < today.sunrise) {
    return _localSecondToUtc(localNow, today.sunrise, offset);
  }

  if (localSeconds < today.sunset) {
    return _localSecondToUtc(localNow, today.sunset, offset);
  }

  final tomorrowLocal = DateTime.utc(
    localNow.year,
    localNow.month,
    localNow.day + 1,
  );

  final tomorrow = _sunSecondsForLocalDay(
    tomorrowLocal,
    offset,
    latitude: latitude,
    longitude: longitude,
    utcOffsetHours: utcOffsetHours,
  );

  return _localSecondToUtc(tomorrowLocal, tomorrow.sunrise, offset);
}
