/// The byte budget of the HTTP cache: what is stored now, and which rows go when
/// it is too much.
library;

import 'package:dpip/core/network/cache/etag_cache_schema.dart';
import 'package:dpip/core/network/cache/etag_touch_buffer.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Counts what is written and drops least-recently-used rows once the total is
/// over [maxBytes].
class EtagByteBudget {
  EtagByteBudget(this._db, this._touches, {required this.maxBytes});

  final SqliteDatabase _db;
  final EtagTouchBuffer _touches;

  /// Ceiling on `SUM(LENGTH(body))`; see [EtagCacheStore.maxBytes].
  final int maxBytes;

  static const String _table = EtagCacheSchema.table;
  static const _readInChunk = EtagCacheSchema.readInChunk;

  /// Rows written between byte-budget sweeps (see [trim]).
  static const _sweepEvery = 96;

  /// Rows read per pass when picking eviction victims (see [trim]).
  static const _trimScanChunk = 512;

  /// Running `SUM(LENGTH(body))`, seeded by the first trim. Replacements are
  /// counted as pure additions between sweeps, so this only ever over-estimates
  /// — which triggers a sweep early rather than letting the store overrun.
  int? _trackedBytes;
  int _writesSinceSweep = 0;

  /// Post-write maintenance, split by what it actually costs.
  ///
  /// **The byte budget** is the expensive half: knowing the total means summing
  /// every blob in the table. That is amortized over [_sweepEvery] writes, or
  /// forced the moment the running total says the store is over budget. Doing
  /// it per write made a viewport of tiles a full-table scan per tile. Nothing
  /// expires by age — only the budget trims, and only once the store is over
  /// it.
  Future<void> noteWrite(int addedBytes, int rows) async {
    _writesSinceSweep += rows;
    final tracked = _trackedBytes;
    if (tracked != null) _trackedBytes = tracked + addedBytes;

    if (maxBytes <= 0) {
      await _db.execute('DELETE FROM $_table');
      _trackedBytes = 0;
      _writesSinceSweep = 0;
      return;
    }

    if (tracked != null &&
        _trackedBytes! <= maxBytes &&
        _writesSinceSweep < _sweepEvery) {
      return;
    }
    // Trim orders by `time` (last-used) — land buffered bumps first, or a
    // just-read entry would look untouched and be swept. Only the trim needs
    // that, which is why the flush sits *under* the guard: above it, every
    // tile batch paid an `UPDATE … IN (…)` transaction for a sweep that was
    // not going to run.
    await _touches.flush();
    await trim();
  }

  /// Recounts stored bytes and drops least-recently-used rows — oldest
  /// (`time`) first — until the total is within [maxBytes]. A no-op (beyond
  /// the recount) when the store is under the ceiling: the budget trims only
  /// when it is actually over.
  Future<void> trim() async {
    _writesSinceSweep = 0;
    var total = await _measureBytes();
    if (total <= maxBytes) {
      _trackedBytes = total;
      return;
    }
    // Only the oldest rows can be victims, and the surplus is normally one
    // sweep's worth of tiles — so page the ordering instead of hauling every
    // key and blob length in the table (tens of thousands of rows at a 350 MB
    // budget) across the platform channel to look at the first few. The `ORDER
    // BY` is unchanged, so the `time` index still serves it without a sort.
    final victims = <String>{};
    for (var offset = 0; total > maxBytes; offset += _trimScanChunk) {
      final rows = await _db.getAll(
        'SELECT key, LENGTH(body) AS b FROM $_table '
        'ORDER BY time ASC LIMIT ? OFFSET ?',
        [_trimScanChunk, offset],
      );
      if (rows.isEmpty) break;
      for (final row in rows) {
        if (total <= maxBytes) break;
        // Rows tie on `time`, so a page boundary may re-show one. Counting a
        // key once keeps the running total exact — an over-count would stop
        // the trim early and leave the store over budget.
        if (!victims.add(row['key'] as String)) continue;
        total -= (row['b'] as num).toInt();
      }
    }
    final keys = victims.toList(growable: false);
    // Chunked for the same bound-parameter ceiling the read path respects: a
    // single `IN (…)` of every victim throws "too many SQL variables" once a
    // trim has to drop more than ~1000 rows, which would abort the sweep.
    for (var i = 0; i < keys.length; i += _readInChunk) {
      final end = i + _readInChunk;
      final chunk = end < keys.length ? keys.sublist(i, end) : keys.sublist(i);
      await _db.execute(
        'DELETE FROM $_table WHERE key IN (${List.filled(chunk.length, '?').join(',')})',
        chunk,
      );
    }
    _trackedBytes = total;
  }

  Future<int> _measureBytes() async {
    final row = await _db.get(
      'SELECT COALESCE(SUM(LENGTH(body)), 0) AS b FROM $_table',
    );
    return (row['b'] as num).toInt();
  }

  /// Starts the running total at zero once every row has been deleted.
  void reset() {
    _trackedBytes = 0;
    _writesSinceSweep = 0;
  }
}
