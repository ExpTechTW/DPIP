/// The `usage_count` table — how often the app was opened, how long it was in
/// the foreground and which screens were visited, one row per day and bucket.
///
/// Durable, and local only. It exists for one screen (the year-in-review
/// story) and for nothing else: **nothing here is ever uploaded**, no request
/// carries it, and no diagnostics dump includes it. A count that never leaves
/// the phone is the whole reason the table can be this plain — no identifiers,
/// no positions, just a day, a bucket name and a number.
///
/// One row per `(day, bucket)`, so a day's history is a handful of rows rather
/// than one row per event: the recorder runs on every app open and every screen
/// push, and a row per event would grow without bound on a device that is left
/// on the map tab all day.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// The table this store owns.
const String usageCountTable = 'usage_count';

/// One bucket's total for one day.
///
/// Buckets are plain strings so the recorder can name a screen without a schema
/// change:
///  - `open` — the app came to the foreground;
///  - `hour:HH` — that same open, counted again under the hour of the day it
///    happened in (Taipei), 00–23;
///  - `fg_seconds` — foreground seconds;
///  - `screen:<routeName>` — one push of a named route.
const String usageOpenBucket = 'open';
const String usageForegroundSecondsBucket = 'fg_seconds';

/// `hour:HH` for [hour] (0–23).
String usageHourBucket(int hour) => 'hour:${hour.toString().padLeft(2, '0')}';

/// `screen:<route>` for [route].
String usageScreenBucket(String route) => 'screen:$route';

/// Which screens were visited, most visited first.
class UsageScreenCount {
  const UsageScreenCount({required this.route, required this.count});

  /// The route's name (`AppRoutes` value), never its path.
  final String route;
  final int count;
}

/// One year of the [UsageStore]'s totals.
class UsageYear {
  const UsageYear({
    required this.year,
    required this.opens,
    required this.activeDays,
    required this.foregroundSeconds,
    required this.hours,
    required this.screens,
    required this.recorded,
    this.since,
  });

  /// A year with nothing in it, which is what a missing table reads as.
  factory UsageYear.empty(int year) => UsageYear(
    year: year,
    opens: 0,
    activeDays: 0,
    foregroundSeconds: 0,
    hours: List<int>.filled(24, 0),
    screens: const [],
    recorded: false,
    since: null,
  );

  final int year;
  final int opens;

  /// Days the app was opened at least once.
  final int activeDays;
  final int foregroundSeconds;

  /// Opens per hour of the day, Taipei time. Always 24 entries, 00 first.
  final List<int> hours;

  /// Distinct screens, most visited first.
  final List<UsageScreenCount> screens;

  /// Whether this year has any row at all. Distinct from "no opens": a day the
  /// app was foregrounded but never opened again still writes `fg_seconds`.
  final bool recorded;

  /// The first day the store ever recorded anything — the day this device
  /// started keeping a history, which is what an empty year's empty state
  /// shows. Null when the store is empty.
  final DateTime? since;

  /// The hour of the day with the most opens, 0–23 (`0` when nothing was
  /// recorded, so a caller never has to handle a null histogram).
  int get busiestHour {
    var best = 0;
    for (var hour = 1; hour < hours.length; hour++) {
      if (hours[hour] > hours[best]) best = hour;
    }
    return best;
  }
}

/// Reads and writes [usageCountTable] in the durable database.
///
/// Modelled on [TremStationStore]'s shape: a nullable handle (a database that
/// would not open is a degraded app, not a dead one), a `static createSchema`
/// that is safe on every open, and every method catching its own errors — this
/// is called from app lifecycle callbacks, where a throw would replace a
/// statistic with a crash.
class UsageStore {
  const UsageStore(this._db);

  /// Null when the durable database would not open: nothing is counted, and
  /// the year-in-review screen simply has no numbers to show.
  final SqliteDatabase? _db;

  /// Creates the table. Safe on every open.
  ///
  /// The primary key is `(day, bucket)` rather than a rowid: a bucket is a
  /// running total, so an increment is an upsert, and "one row per day and
  /// bucket" is then a schema rule rather than a habit.
  static Future<void> createSchema(SqliteDatabase db) => db.execute(
    'CREATE TABLE IF NOT EXISTS $usageCountTable ('
    'day TEXT NOT NULL, '
    'bucket TEXT NOT NULL, '
    'count INTEGER NOT NULL DEFAULT 0, '
    'PRIMARY KEY (day, bucket))',
  );

  /// Adds [by] to [bucket]'s total for [day] (`YYYY-MM-DD`, Asia/Taipei).
  ///
  /// The day is the caller's to decide: the recorder derives it from the
  /// calibrated clock (`AppTime.utc8`), so a device in another timezone still
  /// files its opens under Taipei's calendar.
  Future<void> increment(String day, String bucket, [int by = 1]) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.execute(
        'INSERT INTO $usageCountTable (day, bucket, count) VALUES (?, ?, ?) '
        'ON CONFLICT(day, bucket) DO UPDATE SET count = count + excluded.count',
        [day, bucket, by],
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'recording usage for $day/$bucket');
    }
  }

  /// Everything recorded for [year], aggregated.
  ///
  /// The rows are read and summed here rather than in SQL because a year is at
  /// most a few thousand rows (365 days × a handful of buckets) and the sums
  /// are easier to read, and to test, as Dart.
  Future<UsageYear> year(int year) async {
    final db = _db;
    if (db == null) return UsageYear.empty(year);
    try {
      final rows = await db.getAll(
        'SELECT day, bucket, count FROM $usageCountTable '
        'WHERE day >= ? AND day < ? ORDER BY day',
        ['$year-01-01', '${year + 1}-01-01'],
      );
      if (rows.isEmpty) {
        return UsageYear(
          year: year,
          opens: 0,
          activeDays: 0,
          foregroundSeconds: 0,
          hours: List<int>.filled(24, 0),
          screens: const [],
          recorded: false,
          since: await firstDay(),
        );
      }

      var opens = 0;
      var foregroundSeconds = 0;
      final hours = List<int>.filled(24, 0);
      final screenCounts = <String, int>{};
      final activeDays = <String>{};
      String? firstDayOfYear;

      for (final row in rows) {
        final day = row['day']! as String;
        final bucket = row['bucket']! as String;
        final count = (row['count'] as num?)?.toInt() ?? 0;
        firstDayOfYear ??= day;

        if (bucket == usageOpenBucket) {
          opens += count;
          activeDays.add(day);
          continue;
        }
        if (bucket == usageForegroundSecondsBucket) {
          foregroundSeconds += count;
          continue;
        }
        if (bucket.startsWith('hour:')) {
          final hour = int.tryParse(bucket.substring(5));
          if (hour != null && hour >= 0 && hour < hours.length) {
            hours[hour] += count;
          }
          continue;
        }
        if (bucket.startsWith('screen:')) {
          final route = bucket.substring(7);
          if (route.isEmpty) continue;
          screenCounts[route] = (screenCounts[route] ?? 0) + count;
        }
      }

      final screens =
          [
            for (final entry in screenCounts.entries)
              UsageScreenCount(route: entry.key, count: entry.value),
          ]..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            // A tie is broken by name so two reads of the same data agree.
            return byCount != 0 ? byCount : a.route.compareTo(b.route);
          });

      return UsageYear(
        year: year,
        opens: opens,
        activeDays: activeDays.length,
        foregroundSeconds: foregroundSeconds,
        hours: hours,
        screens: screens,
        recorded: true,
        since: await firstDay() ?? _parseDay(firstDayOfYear),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading usage for $year');
      return UsageYear.empty(year);
    }
  }

  /// The oldest day this store holds, or null when it holds nothing.
  Future<DateTime?> firstDay() async {
    final db = _db;
    if (db == null) return null;
    try {
      final row = await db.getOptional(
        'SELECT MIN(day) AS day FROM $usageCountTable',
      );
      return _parseDay(row?['day'] as String?);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading the first day of usage');
      return null;
    }
  }

  static DateTime? _parseDay(String? day) {
    if (day == null) return null;
    final parsed = DateTime.tryParse(day);
    // A stored day is a Taipei calendar day with no time in it; midnight UTC is
    // only a place to put it so a caller can print a month and a day.
    return parsed == null
        ? null
        : DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
}
