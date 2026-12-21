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
        await cache.fetch(1, () async => result, refresh: true);
        expect(cache.read(1), isNull);
        expect((await fill(1)).valueOrNull, 1);
      }
      await expectLater(
        cache.fetch(1, () => throw StateError('cancelled'), refresh: true),
        throwsStateError,
      );
      expect(cache.length, 0);
      expect((await fill(1)).valueOrNull, 1);
    },
  );
}
