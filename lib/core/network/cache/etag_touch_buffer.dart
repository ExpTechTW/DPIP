/// The last-used bumps of the HTTP cache, buffered so that a burst of reads does
/// not write once per row.
library;

import 'dart:async';

import 'package:dpip/core/network/cache/etag_cache_schema.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Collects the URLs that were read and writes their new `time` in batches.
class EtagTouchBuffer {
  EtagTouchBuffer(this._db, this._lruStamp);

  final SqliteDatabase _db;

  /// The store's next LRU ordering key, taken once per flush.
  final int Function() _lruStamp;

  static const String _table = EtagCacheSchema.table;

  /// Pending last-used bumps — coalesced into batched `UPDATE … IN (…)`.
  final Set<String> _pendingTouch = {};
  Timer? _touchTimer;
  Future<void>? _touchFlushing;

  static const _touchFlushInterval = Duration(milliseconds: 500);
  static const _touchFlushEvery = 48;
  static const _touchInChunk = 64;

  /// Bumps last-used for [url] without reading the body (awaits the flush so
  /// callers that trim by LRU see the updated `time`).
  Future<void> touch(String url) {
    _pendingTouch.add(url);
    return flush();
  }

  void schedule(String url) {
    _pendingTouch.add(url);
    _armTouchFlush();
  }

  /// Batch form of [schedule] — one flush decision per viewport.
  ///
  /// Per-key scheduling re-crossed [_touchFlushEvery] inside the loop, so a
  /// full `readBytesBatch` fired an `UPDATE … IN (…)` transaction every 48
  /// rows while it was still assembling the answer. Coalescing cannot reorder
  /// the LRU: the buffered bump is stamped with the time of the *flush*, so
  /// every key in the batch lands on the same instant either way, and
  /// [EtagByteBudget.noteWrite] still flushes before a trim reads `time`.
  void scheduleAll(Iterable<String> urls) {
    _pendingTouch.addAll(urls);
    _armTouchFlush();
  }

  void _armTouchFlush() {
    if (_pendingTouch.length >= _touchFlushEvery) {
      unawaited(flush());
      return;
    }
    _touchTimer ??= Timer(_touchFlushInterval, () {
      _touchTimer = null;
      unawaited(flush());
    });
  }

  Future<void> flush() async {
    while (true) {
      final inFlight = _touchFlushing;
      if (inFlight != null) {
        await inFlight;
        if (_pendingTouch.isEmpty) return;
        continue;
      }
      if (_pendingTouch.isEmpty) return;
      final done = _flushTouchesBody();
      _touchFlushing = done.whenComplete(() => _touchFlushing = null);
      await done;
      if (_pendingTouch.isEmpty) return;
    }
  }

  Future<void> _flushTouchesBody() async {
    _touchTimer?.cancel();
    _touchTimer = null;
    if (_pendingTouch.isEmpty) return;

    final urls = _pendingTouch.toList(growable: false);
    _pendingTouch.clear();
    final now = _lruStamp();
    try {
      await _db.writeTransaction((tx) async {
        for (var i = 0; i < urls.length; i += _touchInChunk) {
          final end = i + _touchInChunk;
          final chunk = end < urls.length
              ? urls.sublist(i, end)
              : urls.sublist(i);
          await tx.execute(
            'UPDATE $_table SET time = ? WHERE key IN (${List.filled(chunk.length, '?').join(',')})',
            [now, ...chunk],
          );
        }
      });
    } catch (_) {}
  }
}
