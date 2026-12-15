/// The app-usage history the year-in-review card reads.
///
/// Two things matter here and neither is the recording itself: a bucket is a
/// running total (`ON CONFLICT DO UPDATE` must add, not replace), and a year is
/// summed into the four shapes the card draws — opens, active days, foreground
/// seconds, and the per-hour and per-screen breakdowns. A day that only has
/// foreground seconds is still not an "active day": nothing was opened on it.
library;

import 'package:dpip/core/storage/usage_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_db.dart';

void main() {
  test('an increment creates the row, and a repeat adds to it', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);
    final store = UsageStore(db);

    await store.increment('2026-03-04', usageOpenBucket);
    await store.increment('2026-03-04', usageOpenBucket);

    final rows = await db.getAll(
      'SELECT day, bucket, count FROM $usageCountTable',
    );
    expect(rows, hasLength(1), reason: 'one row per (day, bucket)');
    expect(rows.single['count'], 2);
  });

  test('year() sums every bucket of that year', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);
    final store = UsageStore(db);

    await store.increment('2026-03-04', usageOpenBucket);
    await store.increment('2026-03-04', usageOpenBucket);
    await store.increment('2026-03-04', usageHourBucket(9));
    await store.increment('2026-03-04', usageHourBucket(9));
    await store.increment('2026-03-04', usageHourBucket(22));
    await store.increment('2026-03-04', usageForegroundSecondsBucket, 90);
    await store.increment('2026-03-04', usageScreenBucket('home'), 3);
    await store.increment('2026-03-04', usageScreenBucket('more'));

    await store.increment('2026-07-01', usageOpenBucket);
    await store.increment('2026-07-01', usageScreenBucket('home'), 2);
    // A day with no open at all: time in the app, but never a fresh open.
    await store.increment('2026-07-02', usageForegroundSecondsBucket, 30);

    final year = await store.year(2026);
    expect(year.recorded, isTrue);
    expect(year.opens, 3);
    expect(year.activeDays, 2);
    expect(year.foregroundSeconds, 120);
    expect(year.hours, hasLength(24));
    expect(year.hours[9], 2);
    expect(year.hours[22], 1);
    expect(year.hours[10], 0);
    expect(year.busiestHour, 9);
    expect(year.screens.map((screen) => screen.route), [
      'home',
      'more',
    ], reason: 'screens are sorted by count, then by name');
    expect(year.screens.first.count, 5);
    expect(year.since, DateTime.utc(2026, 3, 4));
  });

  test('a year with no rows reads as empty but keeps the first day', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);
    final store = UsageStore(db);

    await store.increment('2026-12-31', usageOpenBucket);

    final year = await store.year(2025);
    expect(year.recorded, isFalse);
    expect(year.opens, 0);
    expect(year.activeDays, 0);
    expect(year.screens, isEmpty);
    expect(year.hours.every((count) => count == 0), isTrue);
    expect(
      year.since,
      DateTime.utc(2026, 12, 31),
      reason: 'the empty state still has a date to open with',
    );
  });

  test('an empty store has no first day at all', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);

    final year = await UsageStore(db).year(2026);
    expect(year.recorded, isFalse);
    expect(year.since, isNull);
  });

  test('a bucket this build does not know is ignored, not summed', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);
    final store = UsageStore(db);

    await store.increment('2026-01-01', 'screen:');
    await store.increment('2026-01-01', 'hour:99');
    expect((await store.year(2026)).opens, 0);
    expect((await store.year(2026)).screens, isEmpty);
  });

  test('without a database it keeps nothing and never throws', () async {
    const store = UsageStore(null);

    await store.increment('2026-01-01', usageOpenBucket);
    final year = await store.year(2026);
    expect(year.opens, 0);
    expect(await store.firstDay(), isNull);
  });

  test('the schema is safe to create on every open', () async {
    final db = openMemoryDb();
    await UsageStore.createSchema(db);
    await UsageStore.createSchema(db);
  });
}
