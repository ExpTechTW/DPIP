/// The `weather_town_day` table — one row per day and township, the day's
/// extremes where the user was.
///
/// The township is part of the key: a day spent in two places is two rows, so
/// one township's high is never filed under the other's name.
///
/// This is a **new** record: it starts the first time the app sees a realtime
/// observation for the user's township, and holds nothing that was not observed
/// since. Durable, local, and never uploaded — the card that reads it says so,
/// and the table has no identifier in it: a day, a township code, a high, a low
/// and a millimetre count.
///
/// Modelled on [UsageStore]: a nullable handle (a database that would not open
/// is a degraded app, not a dead one), a `static createSchema` that is safe on
/// every open, and no method that throws.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// The table this store owns.
const String weatherDayTable = 'weather_town_day';

/// One extreme for one day, as the year card prints it.
class WeatherExtreme {
  const WeatherExtreme({
    required this.day,
    required this.town,
    required this.value,
  });

  /// A Taipei calendar day (`YYYY-MM-DD` in the row), midnight UTC in Dart so
  /// a caller can print a month and a day.
  final DateTime day;

  /// The code of the township it was observed in.
  final String town;
  final double value;
}

/// One year of the [WeatherDayStore]'s rows.
class WeatherYear {
  const WeatherYear({
    required this.year,
    this.hottest,
    this.coldest,
    this.wettest,
    required this.recordedDays,
    this.since,
  });

  /// A year with nothing in it.
  factory WeatherYear.empty(int year) =>
      WeatherYear(year: year, recordedDays: 0);

  final int year;

  /// The day with the highest temperature, and that temperature.
  final WeatherExtreme? hottest;

  /// The day with the lowest temperature, and that temperature.
  final WeatherExtreme? coldest;

  /// The day with the most rain in an hour, and those millimetres.
  final WeatherExtreme? wettest;

  /// Days with at least one observation this year.
  final int recordedDays;

  /// The first day the store ever recorded anything, or null when it is empty.
  final DateTime? since;
}

/// Reads and writes [weatherDayTable] in the durable database.
class WeatherDayStore {
  const WeatherDayStore(this._db);

  /// Null when the durable database would not open: the weather card then has
  /// nothing to show and the recorder silently counts nothing.
  final SqliteDatabase? _db;

  /// Creates the table. Safe on every open.
  ///
  /// A second observation of the same day in the same township is an upsert,
  /// not a second row.
  static Future<void> createSchema(SqliteDatabase db) => db.execute(
    'CREATE TABLE IF NOT EXISTS $weatherDayTable ('
    'day TEXT NOT NULL, '
    'town TEXT NOT NULL, '
    'temp_max REAL, '
    'temp_min REAL, '
    'rain_max REAL, '
    'samples INTEGER NOT NULL DEFAULT 0, '
    'PRIMARY KEY (day, town))',
  );

  /// Files one observation into [town]'s row for [day], widening its extremes.
  ///
  /// Every extreme is NULL-safe on both sides: a day whose first observation
  /// this session lacked a temperature must still take the next one that has
  /// it, and `MAX(NULL, x)` in SQLite is NULL — which would quietly erase the
  /// column for the rest of the day. Both the insert and the update therefore
  /// go through `COALESCE`.
  Future<void> record(
    String day, {
    required String town,
    double? temperature,
    double? rain1h,
  }) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.execute(
        'INSERT INTO $weatherDayTable '
        '(day, town, temp_max, temp_min, rain_max, samples) '
        'VALUES (?, ?, ?, ?, ?, 1) '
        'ON CONFLICT(day, town) DO UPDATE SET '
        'temp_max = MAX('
        'COALESCE(temp_max, excluded.temp_max), '
        'COALESCE(excluded.temp_max, temp_max)), '
        'temp_min = MIN('
        'COALESCE(temp_min, excluded.temp_min), '
        'COALESCE(excluded.temp_min, temp_min)), '
        'rain_max = MAX('
        'COALESCE(rain_max, excluded.rain_max), '
        'COALESCE(excluded.rain_max, rain_max)), '
        'samples = samples + 1',
        [day, town, temperature, temperature, rain1h],
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'recording the weather for $day');
    }
  }

  /// Everything recorded for [year].
  Future<WeatherYear> year(int year) async {
    final db = _db;
    if (db == null) return WeatherYear.empty(year);
    try {
      final from = '$year-01-01';
      final to = '${year + 1}-01-01';
      final row = await db.get(
        'SELECT '
        'COUNT(DISTINCT day) AS days '
        'FROM $weatherDayTable WHERE day >= ? AND day < ?',
        [from, to],
      );
      final days = (row['days'] as num?)?.toInt() ?? 0;
      if (days == 0) {
        return WeatherYear(
          year: year,
          recordedDays: 0,
          since: await firstDay(),
        );
      }
      return WeatherYear(
        year: year,
        recordedDays: days,
        hottest: await _extreme(from, to, 'temp_max', descending: true),
        coldest: await _extreme(from, to, 'temp_min', descending: false),
        wettest: await _extreme(from, to, 'rain_max', descending: true),
        since: await firstDay(),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading the weather of $year');
      return WeatherYear.empty(year);
    }
  }

  /// The oldest day this store holds, or null when it holds nothing.
  Future<DateTime?> firstDay() async {
    final db = _db;
    if (db == null) return null;
    try {
      final row = await db.getOptional(
        'SELECT MIN(day) AS day FROM $weatherDayTable',
      );
      return _parseDay(row?['day'] as String?);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading the first day of weather');
      return null;
    }
  }

  /// The row holding [column]'s extreme in the window, or null when the column
  /// is empty (a year of readings with no temperature, say).
  Future<WeatherExtreme?> _extreme(
    String from,
    String to,
    String column, {
    required bool descending,
  }) async {
    final db = _db!;
    final row = await db.getOptional(
      'SELECT day, town, $column AS value FROM $weatherDayTable '
      'WHERE day >= ? AND day < ? AND $column IS NOT NULL '
      // The key breaks a tie, so the same data always names the same row.
      'ORDER BY $column ${descending ? 'DESC' : 'ASC'}, day, town LIMIT 1',
      [from, to],
    );
    if (row == null) return null;
    final day = _parseDay(row['day'] as String?);
    final value = (row['value'] as num?)?.toDouble();
    final town = row['town'] as String?;
    if (day == null || town == null || value == null) return null;
    return WeatherExtreme(day: day, town: town, value: value);
  }

  static DateTime? _parseDay(String? day) {
    if (day == null) return null;
    final parsed = DateTime.tryParse(day);
    return parsed == null
        ? null
        : DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
}
