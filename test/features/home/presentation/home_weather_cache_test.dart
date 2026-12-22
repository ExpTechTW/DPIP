import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/home/presentation/home_weather_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var elapsed = Duration.zero;
  late HomeWeatherCache<int, int?> cache;

  setUp(() {
    elapsed = Duration.zero;
    cache = HomeWeatherCache(() => elapsed, const Duration(minutes: 1));
  });

  Future<Result<int?>> fill(int key) =>
      cache.fetch(key, () async => Ok(key), refresh: false);

  test('a pending read is a hit and moves the entry to the MRU end', () async {
    for (var i = 0; i < 4; i++) {
      await fill(i);
    }
    final gate = Completer<Result<int?>>();
    final work = cache.fetch(0, () => gate.future, refresh: true);
    expect(cache.read(0), 0);
    expect(fill(0), same(work));
    await fill(4);
    expect(cache.read(1), isNull);
    gate.complete(const Ok(10));
    await work;
    expect(cache.read(0), 10);
  });

  for (final outcome in const <Result<int?>>[
    Err(NetworkFailure('offline')),
    Err(TimeoutFailure('timeout')),
    Err(DecodeFailure('malformed')),
    Ok(null),
    Ok(3, stale: Staleness(failure: NetworkFailure('saved'))),
  ]) {
    test(
      'retain until the original deadline after $outcome ${outcome.failureOrNull?.runtimeType} ${outcome.valueOrNull}',
      () async {
        await fill(1);
        elapsed = const Duration(seconds: 59);
        expect(
          await cache.fetch(1, () async => outcome, refresh: true),
          same(outcome),
        );
        expect(cache.read(1), 1);
        elapsed = const Duration(minutes: 1);
        expect(cache.read(1), isNull);
        expect((await fill(1)).valueOrNull, 1);
      },
    );
  }

  test('throws propagate without deleting a valid entry', () async {
    await fill(1);
    await expectLater(
      cache.fetch(1, () => throw StateError('boom'), refresh: true),
      throwsStateError,
    );
    expect(cache.read(1), 1);
  });

  for (final success in [false, true]) {
    test('a request crosses the exact deadline (success=$success)', () async {
      await fill(1);
      final gate = Completer<Result<int?>>();
      final work = cache.fetch(1, () => gate.future, refresh: true);
      elapsed = const Duration(minutes: 1);
      expect(cache.read(1), isNull);
      expect(fill(1), same(work));
      gate.complete(
        success ? const Ok(2) : const Err(TimeoutFailure('timeout')),
      );
      await work;
      expect(cache.read(1), success ? 2 : null);
    });
  }

  for (final evict in [false, true]) {
    test(
      'retiring an entry revokes its in-flight refill (evict=$evict)',
      () async {
        await fill(0);
        final gate = Completer<Result<int?>>();
        var published = false;
        final work = cache.fetch(
          0,
          () => gate.future,
          refresh: true,
          onAccepted: (_) => published = true,
        );
        if (evict) {
          for (var i = 1; i <= 4; i++) {
            await fill(i);
          }
        } else {
          cache.removeWhere((key) => key == 0);
        }
        gate.complete(const Ok(42));
        await work;
        expect(cache.read(0), isNull);
        expect(published, isFalse);
      },
    );
  }

  test('hits update eviction order but never extend the deadline', () async {
    for (var i = 0; i < 4; i++) {
      await fill(i);
    }
    elapsed = const Duration(milliseconds: 59999);
    expect(cache.read(0), 0);
    await fill(4);
    expect(cache.length, 4);
    expect(cache.read(1), isNull);
    expect(cache.read(0), 0);
    elapsed = const Duration(minutes: 1);
    expect(cache.read(0), isNull);
    expect(cache.read(4), 4);
  });

  test('overlapping requests share an operation until replaced', () async {
    final first = Completer<Result<int?>>();
    final last = Completer<Result<int?>>();
    final initial = cache.fetch(1, () => first.future, refresh: false);
    expect(fill(1), same(initial));
    final replacement = cache.fetch(1, () => last.future, refresh: true);
    first.complete(const Ok(1));
    await initial;
    expect(cache.read(1), isNull);
    expect(fill(1), same(replacement));
    last.complete(const Ok(2));
    await replacement;
    expect(cache.read(1), 2);
  });

  test('eviction and disposal fence even late successful operations', () async {
    final pending = List.generate(6, (_) => Completer<Result<int?>>());
    final work = [
      for (var i = 0; i < pending.length; i++)
        cache.fetch(i, () => pending[i].future, refresh: false),
    ];
    expect(cache.pendingCount, 4);
    await fill(0);
    expect(fill(5), same(work.last));
    pending.first.complete(const Ok(42));
    await work.first;
    expect(cache.read(0), 0);
    cache.clear();
    for (final request in pending.skip(1)) {
      request.complete(const Ok(99));
    }
    await Future.wait(work);
    expect(cache.length, 0);
    expect(cache.pendingCount, 0);
  });

  test(
    'a regressing reply crossing expiry cannot resurrect either batch',
    () async {
      final ordered = HomeWeatherCache<int, int>(
        () => elapsed,
        const Duration(seconds: 60),
        older: (a, b) => a > b,
      );
      await ordered.fetch(1, () async => const Ok(20), refresh: false);
      final gate = Completer<Result<int>>();
      final work = ordered.fetch(1, () => gate.future, refresh: true);
      elapsed = const Duration(seconds: 60);
      expect(ordered.read(1), isNull);
      gate.complete(const Ok(10));
      expect((await work).isOk, isFalse);
      expect(ordered.read(1), isNull);
    },
  );

  test('authoritative absence retires a hit, a stale null does not', () async {
    cache = HomeWeatherCache(
      () => elapsed,
      const Duration(minutes: 1),
      nullMeansAbsent: true,
    );
    for (final absent in const <Result<int?>>[
      Ok(null),
      Err(NotFoundFailure('gone')),
      Err(NoDataFailure('empty')),
    ]) {
      await fill(1);
      await cache.fetch(
        1,
        () async => const Ok(
          null,
          stale: Staleness(failure: NetworkFailure('offline')),
        ),
        refresh: true,
      );
      expect(cache.read(1), 1);
      await cache.fetch(1, () async => absent, refresh: true);
      expect(cache.read(1), isNull);
    }
  });

  test(
    'no station, failures and saved bodies cannot satisfy a retry',
    () async {
      for (final result in const <Result<int?>>[
        Ok(null),
        Err(NetworkFailure('cancelled')),
        Err(TimeoutFailure('timeout')),
        Ok(3, stale: Staleness(failure: NetworkFailure('offline'))),
      ]) {
        // Exercise each cold miss independently. The successful retry in
        // the preceding iteration would otherwise make this a warm refresh.
        cache.clear();
        await cache.fetch(1, () async => result, refresh: true);
        expect(cache.read(1), isNull);
        expect((await fill(1)).valueOrNull, 1);
      }
      cache.clear();
      await expectLater(
        cache.fetch(1, () => throw StateError('cancelled'), refresh: true),
        throwsStateError,
      );
      expect(cache.length, 0);
      expect((await fill(1)).valueOrNull, 1);
    },
  );
}
