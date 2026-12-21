import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/settings/region_store.dart';

/// One Home product, owned by one controller (and its repository). A read only
/// changes LRU order. It never changes the source time or the reuse deadline.
final class HomeWeatherCache<K, T> {
  HomeWeatherCache(this._elapsed, this._ttl, {this._older});

  final bool Function(T previous, T next)? _older;

  // One slot per selectable town, including Current. GPS movement and editing
  // the saved list can otherwise grow both maps for the lifetime of the app.
  static const _capacity = RegionStore.maxSaved + 1;
  final Duration Function() _elapsed;
  final Duration _ttl;
  final _entries = <K, ({T value, Duration until})>{};
  final _pending = <K, Future<Result<T>>>{};

  int get length => _entries.length;

  T? read(K key) {
    if (_pending.containsKey(key)) return null;
    final entry = _entries.remove(key);
    if (entry == null || _elapsed() >= entry.until) return null;
    _entries[key] = entry;
    return entry.value;
  }

  /// Called on a miss, or to explicitly revalidate even a warm selection.
  /// A replacement also revokes the old operation's right to fill this key.
  Future<Result<T>> fetch(
    K key,
    Future<Result<T>> Function() request, {
    required bool refresh,
    void Function(T)? onAccepted,
  }) {
    final active = _pending[key];
    if (!refresh && active != null) return active;
    _pending.remove(key);
    if (_pending.length == _capacity) _pending.remove(_pending.keys.first);

    late final Future<Result<T>> operation;
    operation = Future.sync(request)
        .then((result) {
          if (!identical(_pending[key], operation)) return result;
          final previous = _entries.remove(key);
          if (result is Ok<T> && result.stale == null && result.value != null) {
            final now = _elapsed();
            if (_entries.length == _capacity) {
              _entries.remove(_entries.keys.first);
            }
            // Failover can return a different batch even for a newer request.
            // Reuse the newer sample only within its ORIGINAL deadline.
            if (previous != null &&
                now < previous.until &&
                (_older?.call(previous.value, result.value) ?? false)) {
              _entries[key] = previous;
              return Ok<T>(previous.value);
            }
            _entries[key] = (value: result.value, until: now + _ttl);
            onAccepted?.call(result.value);
          }
          return result;
        })
        .onError((Object error, StackTrace stack) {
          if (identical(_pending[key], operation)) _entries.remove(key);
          Error.throwWithStackTrace(error, stack);
        })
        .whenComplete(() {
          if (identical(_pending[key], operation)) _pending.remove(key);
        });
    _pending[key] = operation;
    return operation;
  }

  void removeWhere(bool Function(K key) remove) {
    _entries.removeWhere((key, _) => remove(key));
    _pending.removeWhere((key, _) => remove(key));
  }

  /// Repository methods return Results, with no transport cancellation API.
  /// Detach superseded work without cancelling a Future another reader awaits.
  void detach() => _pending.clear();

  void clear() {
    detach();
    _entries.clear();
  }
}
