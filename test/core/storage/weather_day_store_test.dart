/// The weather history the review's weather card reads.
///
/// The interesting part is not the insert but the *upsert*: a day is written
/// many times, and one of those writes can be missing a temperature or a rain
/// reading. `MAX(NULL, x)` is NULL in SQLite, so a naive widening wipes the
/// column for the rest of the day — which on the card reads as "no hottest day
/// this year" for a year that had plenty.
library;

import 'package:dpip/core/storage/weather_day_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_db.dart';

Future<WeatherDayStore> _store() async {
  final db = openMemoryDb();
  await WeatherDayStore.createSchema(db);
  return WeatherDayStore(db);
}

void main() {
  test('a day keeps its highest, lowest and wettest reading', () async {
    final store = await _store();

    await store.record('2026-07-21', town: 'A', temperature: 31.2, rain1h: 2);
    await store.record('2026-07-21', town: 'A', temperature: 36.8, rain1h: 0.5);
    await store.record(
      '2026-07-21',
      town: 'A',
      temperature: 28.4,
      rain1h: 12.4,
    );

    final year = await store.year(2026);
    expect(year.recordedDays, 1);
    expect(year.hottest?.value, 36.8);
    expect(year.coldest?.value, 28.4);
    expect(year.wettest?.value, 12.4);
    expect(year.hottest?.day, DateTime.utc(2026, 7, 21));
  });

  test(
    'a reading with no temperature does not erase the day\'s extremes',
    () async {
      final store = await _store();

      await store.record('2026-07-21', town: 'A', temperature: 30.0);
      // The next observation has rain but no temperature.
      await store.record('2026-07-21', town: 'A', rain1h: 5);
      await store.record('2026-07-21', town: 'A', temperature: 33.5);

      final year = await store.year(2026);
      expect(
        year.hottest?.value,
        33.5,
        reason: 'the middle write must not have nulled the column',
      );
      expect(year.coldest?.value, 30.0);
      expect(year.wettest?.value, 5);
    },
  );

  test('a day in two townships keeps each one\'s weather apart', () async {
    final store = await _store();

    await store.record('2026-07-21', town: 'A', temperature: 35, rain1h: 1);
    await store.record('2026-07-21', town: 'B', temperature: 18, rain1h: 40);
    await store.record('2026-07-21', town: 'A', temperature: 30);

    final year = await store.year(2026);
    expect(year.recordedDays, 1, reason: 'two rows, one day');
    expect((year.hottest?.town, year.hottest?.value), ('A', 35));
    expect((year.coldest?.town, year.coldest?.value), ('B', 18));
    expect((year.wettest?.town, year.wettest?.value), ('B', 40));
  });

  test('a day that only ever had rain still reports rain', () async {
    final store = await _store();

    await store.record('2026-08-03', town: 'A', rain1h: 84.5);

    final year = await store.year(2026);
    expect(year.recordedDays, 1);
    expect(year.hottest, isNull);
    expect(year.coldest, isNull);
    expect(year.wettest?.value, 84.5);
  });

  test('year() picks the day of each extreme', () async {
    final store = await _store();

    await store.record('2026-01-12', town: 'A', temperature: 7.4);
    await store.record('2026-07-21', town: 'A', temperature: 36.8);
    await store.record('2026-08-03', town: 'A', rain1h: 84.5);
    await store.record('2026-03-09', town: 'A', temperature: 20.1, rain1h: 3);

    final year = await store.year(2026);
    expect(year.recordedDays, 4);
    expect(year.hottest?.day, DateTime.utc(2026, 7, 21));
    expect(year.coldest?.day, DateTime.utc(2026, 1, 12));
    expect(year.wettest?.day, DateTime.utc(2026, 8, 3));
    expect(year.since, DateTime.utc(2026, 1, 12));
  });

  test('a year with no rows is empty but keeps the first day', () async {
    final store = await _store();

    await store.record('2026-12-31', town: 'A', temperature: 18);

    final year = await store.year(2025);
    expect(year.recordedDays, 0);
    expect(year.hottest, isNull);
    expect(year.since, DateTime.utc(2026, 12, 31));
  });

  test('an empty store has no first day at all', () async {
    final store = await _store();

    final year = await store.year(2026);
    expect(year.recordedDays, 0);
    expect(year.since, isNull);
    expect(await store.firstDay(), isNull);
  });

  test('without a database nothing is kept and nothing throws', () async {
    const store = WeatherDayStore(null);

    await store.record('2026-07-21', town: 'A', temperature: 30.0);
    expect((await store.year(2026)).recordedDays, 0);
    expect(await store.firstDay(), isNull);
  });

  test('the schema is safe to create on every open', () async {
    final db = openMemoryDb();
    await WeatherDayStore.createSchema(db);
    await WeatherDayStore.createSchema(db);
  });
}
