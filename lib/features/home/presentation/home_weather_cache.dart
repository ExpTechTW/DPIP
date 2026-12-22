import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/settings/region_store.dart';

final class _Entry<T> {
  _Entry(this.value, this.until);

  final T value;
  final Duration until;
  Failure? failure;
}

/// One Home product, owned by one controller (and its repository). A read only
/// changes LRU order. It never changes the source time or the reuse deadline.
final class HomeWeatherCache<K, T> {
  HomeWeatherCache(
    this._elapsed,
    this._ttl, {
    this._older,
    this.nullMeansAbsent = false,
  });

  final bool Function(T previous, T next)? _older;
  // Only realtime has an authoritative null: the API's empty station object.
  final bool nullMeansAbsent;

  // One slot per selectable town, including Current. GPS movement and editing
  // the saved list can otherwise grow both maps for the lifetime of the app.
  static const _capacity = RegionStore.maxSaved + 1;
  final Duration Function() _elapsed;
  final Duration _ttl;
  final _entries = <K, _Entry<T>>{};
  final _pending = <K, Future<Result<T>>>{};

  int get length => _entries.length;
  int get pendingCount => _pending.length;
  bool pending(K key) => _pending.containsKey(key);

  _Entry<T>? _fresh(K key) {
    final entry = _entries[key];
    if (entry == null || _elapsed() < entry.until) return entry;
    // Expiry is not an eviction of the in-flight replacement.
    _entries.remove(key);
    return null;
  }

  T? peek(K key) => _fresh(key)?.value;
  Failure? failure(K key) => _fresh(key)?.failure;
  Duration? expiresAt(K key) => _fresh(key)?.until;

  Duration remaining(K key) {
    final until = _entries[key]?.until;
    return until == null ? Duration.zero : until - _elapsed();
  }

  T? read(K key) {
    final entry = _fresh(key);
    if (entry == null) return null;
    _entries.remove(key);
    _entries[key] = entry;
    return entry.value;
  }

  /// Called on a miss, to observe an ongoing refresh, or to revalidate a hit.
  /// Install ownership before calling out, even for synchronous re-entry.
  Future<Result<T>> fetch(
    K key,
    Future<Result<T>> Function() request, {
    required bool refresh,
    // Only the owner may classify a direct response. A rejected response
    // records a failure without replacing or extending the last good entry.
    Failure? Function(T)? validate,
    void Function(T)? onAccepted,
    void Function()? onAbsent,
  }) {
    final active = _pending.remove(key);
    if (!refresh && active != null) return _pending[key] = active;
    if (_pending.length == _capacity) _pending.remove(_pending.keys.first);

    final previous = _fresh(key);
    final operation = Completer<Result<T>>();
    _pending[key] = operation.future;
    operation.complete(
      Future.sync(request)
          .then((result) {
            if (!identical(_pending[key], operation.future)) return result;
            final failure = switch (result) {
              Err(:final failure) => failure,
              Ok(:final stale) => stale?.failure,
            };
            final value = result.valueOrNull;
            if (result is Err<T> &&
                    (failure is NotFoundFailure || failure is NoDataFailure) ||
                nullMeansAbsent && failure == null && value == null) {
              _entries.remove(key);
              onAbsent?.call();
            } else if (failure != null || value == null) {
              _fresh(key)?.failure = failure;
            } else {
              // A delayed failover can cross the deadline. Neither batch is then
              // reusable: do not give the older one a brand new lifetime.
              final rejected =
                  validate?.call(value) ??
                  (previous != null &&
                          (_older?.call(previous.value, value) ?? false)
                      ? const UnexpectedFailure('Regressing weather batch')
                      : null);
              if (rejected != null) {
                _fresh(key)?.failure = rejected;
                return Err<T>(rejected);
              }
              final now = _elapsed();
              _entries.remove(key);
              _entries.removeWhere((_, entry) => now >= entry.until);
              if (_entries.length == _capacity) {
                final victim = _entries.keys.first;
                _entries.remove(victim);
                _pending.remove(victim);
              }
              _entries[key] = _Entry(value, now + _ttl);
              onAccepted?.call(value);
            }
            return result;
          })
          .whenComplete(() {
            if (identical(_pending[key], operation.future)) {
              _pending.remove(key);
            }
          }),
    );
    return operation.future;
  }

  void removeWhere(bool Function(K key) remove) {
    _entries.removeWhere((key, _) => remove(key));
    _pending.removeWhere((key, _) => remove(key));
  }

  /// Repository methods return Results, with no transport cancellation API.
  /// Detach superseded work without cancelling a Future another reader awaits.
  void detachWhere(bool Function(K key) revoke) {
    _pending.removeWhere((key, _) => revoke(key));
  }

  void clear() {
    _pending.clear();
    _entries.clear();
  }
}
