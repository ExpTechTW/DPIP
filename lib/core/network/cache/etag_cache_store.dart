/// On-disk ETag response cache backed by **SQLite**.
///
/// Schema v2 stores JSON and binary as body blobs (no gzip-of-JSON-of-base64
/// envelope):
/// - **JSON** — always gzip-1.
/// - **Binary** — gzip-1 whenever it shrinks: basemap PBF / MVT / protobuf /
///   PDF / text / SVG / … Already entropy-packed formats (WebP / JPEG / PNG /
///   zip / woff / …) stay raw — outer gzip is a no-op or expands them.
///
/// Hot path is SQLite only — no Dart-side decoded LRU. Repeated reads rely on
/// SQLite's pager / page cache (see [EtagCacheSchema.defaultPageCacheKiB]).
///
/// **Tile storms are the design constraint.** A map viewport asks for dozens of
/// tiles at once, so the batch forms — [readBytesBatch] / [writeBytesBatch] —
/// are the real API: one `IN` query and one transaction per burst, with any
/// gzip work for the whole batch done in a single isolate hop rather than one
/// per row.
///
/// Eviction: byte budget only. Entries live until the store's total body size
/// passes [maxBytes]; then the least-recently-used rows drop, oldest (`time`)
/// first, until the total is back under the ceiling. Nothing expires by age —
/// a 30-day-old map tile that is still being hit keeps its slot. The byte
/// budget is **amortized**, because knowing the total means summing every blob
/// in the table — running that per tile written made a scrub quadratic on the
/// UI isolate. Last-used bumps are likewise **buffered** and flushed in
/// batches (same idea as [NetworkUsageStore]). All ops best-effort.
///
/// When a [NetworkUsageStore] is wired, every successful [readBytes] serve
/// records one hit + saved wire bytes — callers must not also meter those
/// serves.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dpip/core/network/cache/etag_body_codec.dart';
import 'package:dpip/core/network/cache/etag_byte_budget.dart';
import 'package:dpip/core/network/cache/etag_cache_entry.dart';
import 'package:dpip/core/network/cache/etag_cache_schema.dart';
import 'package:dpip/core/network/cache/etag_touch_buffer.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:sqlite_async/sqlite_async.dart';

export 'package:dpip/core/network/cache/etag_cache_entry.dart';

/// See library doc.
class EtagCacheStore {
  EtagCacheStore(this._db, {this.maxBytes = defaultMaxBytes, this._usage}) {
    // Seed the monotonic LRU key from what is already stored, so a clock that
    // moved back between runs cannot make this session's writes sort under the
    // last session's. Best-effort: a failure only costs ordering, and the
    // first write re-establishes it.
    unawaited(
      _db
          .get('SELECT MAX(time) AS newest FROM $_table')
          .then((row) {
            final newest = (row['newest'] as num?)?.toInt() ?? 0;
            if (newest > _lastStamp) _lastStamp = newest;
          })
          .catchError((Object _) {}),
    );
  }

  final SqliteDatabase _db;

  /// Optional traffic accounting for binary [readBytes] hits. Callers must not
  /// also [NetworkUsageStore.record] those serves — misses / JSON `304`s stay
  /// at the interceptor / MapLibre put path.
  final NetworkUsageStore? _usage;

  /// Ceiling on `SUM(LENGTH(body))` — least-recently-used rows drop first,
  /// oldest (`time`) first, only once the store is over it. Entries never
  /// expire by age.
  final int maxBytes;

  /// Default size budget (~350 MB of body blobs on disk).
  static const int defaultMaxBytes = 350 * 1024 * 1024;

  static const String _table = EtagCacheSchema.table;
  static const int kindJson = EtagCacheSchema.kindJson;
  static const int kindBinary = EtagCacheSchema.kindBinary;

  /// Binary body stored as gzip-1 of the decoded bytes (PBF / MVT / …).
  static const int kindBinaryGzip = EtagCacheSchema.kindBinaryGzip;

  /// Marks a row that came with the app rather than from a server.
  ///
  /// A seeded row is a fallback, not a response: no origin ever sent it, so it
  /// must never pass for one. Its ETag says so — never a server's, never the
  /// URL hash an immutable download is stored under — and every reader that
  /// treats a row as authoritative checks it (see [isSeedEtag]). The version
  /// after the prefix is the bundle's content version, which is how a newer
  /// bundle knows to replace an older one's rows.
  static const String _seedEtagPrefix = 'W/"seed-';

  /// The ETag rows planted from bundle [version] carry.
  static String seedEtag(String version) => '$_seedEtagPrefix$version"';

  /// Whether [etag] marks a row the app planted ([seedBytesBatch]) rather than
  /// one a server sent.
  static bool isSeedEtag(String etag) => etag.startsWith(_seedEtagPrefix);

  /// Last-used bumps waiting to be written.
  late final EtagTouchBuffer _touches = EtagTouchBuffer(_db, _lruStamp);

  /// The size total and the eviction that keeps it under [maxBytes].
  late final EtagByteBudget _budget = EtagByteBudget(
    _db,
    _touches,
    maxBytes: maxBytes,
  );

  /// Bound parameters per `IN (…)` — well under SQLite's variable limit.
  static const _readInChunk = EtagCacheSchema.readInChunk;

  /// JSON body length (code units, so ~bytes for the ASCII these are) above
  /// which the write-side gzip is worth an isolate hop — the same 16 KB line
  /// [readJson] draws for the inflate. Below it a spawn (plus copying the
  /// body across) costs more than the deflate it moves.
  static const _jsonIsolateThreshold = 16 * 1024;

  static const String _fetchedColumn = EtagCacheSchema.fetchedColumn;

  /// Creates or updates the cache table — see [EtagCacheSchema.createSchema].
  static Future<void> createSchema(SqliteDatabase db) =>
      EtagCacheSchema.createSchema(db);

  /// Opens the cache file with its read settings — see [EtagCacheSchema.open].
  static SqliteDatabase open({
    required String path,
    int pageCacheKiB = EtagCacheSchema.defaultPageCacheKiB,
  }) => EtagCacheSchema.open(path: path, pageCacheKiB: pageCacheKiB);

  /// Returns the cached **JSON** entry for [url], or null on a miss.
  Future<CachedResponse?> read(String url) async {
    try {
      final row = await _queryRow(url);
      if (row == null || (row['kind'] as int) != kindJson) return null;
      _touches.schedule(url);
      final bodyBlob = row['body'] as Uint8List;
      final body = await EtagBodyCodec.decodeJsonBody(bodyBlob);
      return CachedResponse(
        etag: row['etag'] as String,
        body: body,
        contentType: row['content_type'] as String?,
        size: (row['size'] as num).toInt(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Returns the cached JSON entry for [url] **decoded to its object**, or
  /// null on a miss or a corrupt body.
  ///
  /// The parse rides the same worker hop the gunzip already pays: the 304
  /// revalidation path is the app's hottest cache path (the station
  /// catalogues are 65–130 KB and almost never change), and `read()` +
  /// `jsonDecode` on the caller's side put exactly that parse on the UI
  /// isolate — the one path Dio's own ≥50 KB isolate offload cannot see,
  /// because a 304 has no body for the transformer to parse.
  Future<CachedJson?> readJson(String url, {EntryFilter? accept}) async {
    try {
      final row = await _queryRow(url);
      if (row == null || (row['kind'] as int) != kindJson) return null;
      final etag = row['etag'] as String;
      if (accept != null && !accept(url, etag)) return null;
      _touches.schedule(url);
      final blob = row['body'] as Uint8List;
      final Object? data;
      if (blob.length >= 2 && blob[0] == 0x1f && blob[1] == 0x8b) {
        data = blob.length > 16 * 1024
            // One hop for gunzip + utf8 + parse. The fused decoder is the
            // same pair Dio uses, so the object shape is identical to a
            // fresh response's.
            ? await Isolate.run(
                () => const Utf8Decoder()
                    .fuse(const JsonDecoder())
                    .convert(gzip.decode(blob)),
              )
            : const Utf8Decoder()
                  .fuse(const JsonDecoder())
                  .convert(gzip.decode(blob));
      } else {
        data = const Utf8Decoder().fuse(const JsonDecoder()).convert(blob);
      }
      final fetched = (row[_fetchedColumn] as num?)?.toInt();
      return CachedJson(
        etag: etag,
        data: data,
        size: (row['size'] as num).toInt(),
        fetchedAt: fetched == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(fetched, isUtc: true),
      );
    } catch (_) {
      // A corrupt entry reads as a miss: the interceptor then rejects the
      // 304 as retryable and the retry fetches a full 200 — safer than
      // surfacing a decode throw from inside an interceptor.
      return null;
    }
  }

  /// Returns the cached **binary** entry for [url], or null on a miss.
  ///
  /// Reads SQLite (inflate when [kindBinaryGzip]). Every successful serve is
  /// metered once via [_usage] when wired. [touch] schedules an async last-used
  /// bump. A row [accept] turns down reads as a miss, before it is inflated,
  /// touched or metered. [recordHit] can be disabled when reading ahead of
  /// revalidation, when the entry may never be served.
  Future<CachedBytes?> readBytes(
    String url, {
    bool touch = true,
    bool recordHit = true,
    EntryFilter? accept,
  }) async {
    try {
      final row = await _queryRow(url);
      if (row == null) return null;
      if (accept != null && !accept(url, row['etag'] as String)) return null;
      final kind = row['kind'] as int;
      if (kind != kindBinary && kind != kindBinaryGzip) return null;
      if (touch) _touches.schedule(url);
      final blob = row['body'] as Uint8List;
      // The raw blob is served as-is: sqlite_async already hands over a
      // Uint8List this isolate owns (it crossed from the database isolate),
      // nothing else holds it, and no caller writes into it — so the copy
      // that used to sit here doubled every WebP tile for no reader.
      final bytes = kind == kindBinaryGzip
          ? await EtagBodyCodec.gunzip(blob)
          : blob;
      final entry = CachedBytes(
        etag: row['etag'] as String,
        bytes: bytes,
        contentType: row['content_type'] as String?,
        size: (row['size'] as num).toInt(),
      );
      if (recordHit) _recordBinaryHit(entry);
      return entry;
    } catch (_) {
      return null;
    }
  }

  /// Reads many binary entries in **one** SQLite round-trip, keyed by URL.
  ///
  /// This is the tile hot path: a map viewport resolves as a single `IN` query
  /// plus at most one isolate hop for the whole batch, instead of N queries and
  /// N isolate spawns. Missing URLs are simply absent from the result. Every
  /// hit is metered once, exactly as [readBytes] does.
  ///
  /// Rows [accept] turns down are absent too, and cost nothing past the query:
  /// they are dropped before the inflate, the touch and the meter.
  Future<Map<String, CachedBytes>> readBytesBatch(
    List<String> urls, {
    bool touch = true,
    EntryFilter? accept,
  }) async {
    if (urls.isEmpty) return const {};
    try {
      final rows = <Map<String, Object?>>[];
      for (var i = 0; i < urls.length; i += _readInChunk) {
        final end = i + _readInChunk;
        final chunk = end < urls.length
            ? urls.sublist(i, end)
            : urls.sublist(i);
        rows.addAll(
          await _db.getAll(
            'SELECT key, etag, content_type, kind, body, size FROM $_table '
            'WHERE key IN (${List.filled(chunk.length, '?').join(',')})',
            chunk,
          ),
        );
      }
      if (accept != null) {
        rows.removeWhere(
          (row) => !accept(row['key'] as String, row['etag'] as String),
        );
      }
      if (rows.isEmpty) return const {};

      // Collect every compressed body first so the whole batch inflates in one
      // hop — `Isolate.run` per row costs more than the decode it moves off.
      final compressed = <String, Uint8List>{};
      var compressedBytes = 0;
      for (final row in rows) {
        if ((row['kind'] as int) != kindBinaryGzip) continue;
        final blob = row['body'] as Uint8List;
        compressed[row['key'] as String] = blob;
        compressedBytes += blob.length;
      }
      final inflated = await EtagBodyCodec.gunzipAll(
        compressed,
        compressedBytes,
      );

      // The batch touches and meters **once** at the end. Doing either per row
      // turned one viewport into a burst of transactions: the touch buffer
      // crossed its flush count several times mid-loop, and so did the usage
      // store's own flush counter. What lands is identical either way — the
      // touch `time` is stamped at flush, and the usage aggregate is a sum.
      final out = <String, CachedBytes>{};
      final served = <String>[];
      var savedBytes = 0;
      for (final row in rows) {
        final kind = row['kind'] as int;
        if (kind != kindBinary && kind != kindBinaryGzip) continue;
        final key = row['key'] as String;
        // Same as [readBytes]: the raw blob is already this isolate's own.
        final bytes = kind == kindBinaryGzip
            ? inflated[key]
            : row['body'] as Uint8List;
        if (bytes == null) continue;
        final entry = CachedBytes(
          etag: row['etag'] as String,
          bytes: bytes,
          contentType: row['content_type'] as String?,
          size: (row['size'] as num).toInt(),
        );
        served.add(key);
        savedBytes += entry.size;
        out[key] = entry;
      }
      if (served.isEmpty) return out;
      if (touch) _touches.scheduleAll(served);
      _recordBinaryHits(served.length, savedBytes);
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Returns just the cached ETag for [url], or null on a miss.
  /// A request that needs a specific body representation can require it.
  Future<String?> readEtag(String url, {bool? binary}) async {
    try {
      final row = await _db.getOptional(
        'SELECT etag, kind FROM $_table WHERE key = ? LIMIT 1',
        [url],
      );
      if (row == null) return null;
      final kind = row['kind'];
      if (binary == true && kind != kindBinary && kind != kindBinaryGzip) {
        return null;
      }
      if (binary == false && kind != kindJson) return null;
      _touches.schedule(url);
      return row['etag'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// The ETag of each of [urls] that has a row, keyed by URL.
  ///
  /// A presence probe, not a read: no body crosses from the database, nothing
  /// is touched (a probe is not a use) and nothing is metered. A failure reads
  /// as "nothing stored", which is the safe answer for [seedBytesBatch]'s
  /// caller — its writes are guarded row by row anyway.
  Future<Map<String, String>> etagsFor(List<String> urls) async {
    final out = <String, String>{};
    try {
      for (var i = 0; i < urls.length; i += _readInChunk) {
        final end = i + _readInChunk;
        final chunk = end < urls.length
            ? urls.sublist(i, end)
            : urls.sublist(i);
        final rows = await _db.getAll(
          'SELECT key, etag FROM $_table '
          'WHERE key IN (${List.filled(chunk.length, '?').join(',')})',
          chunk,
        );
        for (final row in rows) {
          out[row['key'] as String] = row['etag'] as String;
        }
      }
    } catch (_) {
      return const {};
    }
    return out;
  }

  /// Plants bundled bodies under [etag] (a [seedEtag]) and returns how many
  /// rows it wrote.
  ///
  /// **Never over a server's answer.** A row is inserted where nothing is
  /// stored, replaced only when it is itself a seed from a *different* bundle,
  /// and otherwise left alone. The guard is in the statements rather than in a
  /// read beforehand, so a tile the network delivers while seeding runs still
  /// wins: whichever of the two lands second, the network's row is the one left
  /// standing.
  ///
  /// The bodies are stored exactly as given — a gzip member as
  /// [kindBinaryGzip], an empty body as [kindBinary] — so planting inflates
  /// and compresses nothing. `size` is 0: no download produced them, so a hit
  /// on one saves no traffic. One statement, prepared once and run for every
  /// row in one transaction.
  Future<int> seedBytesBatch(
    List<SeedWrite> rows, {
    required String etag,
    String contentType = 'application/octet-stream',
  }) async {
    if (rows.isEmpty) return 0;
    try {
      final now = _lruStamp();
      var bytes = 0;
      final written = await _db.writeTransaction((tx) async {
        final before = await tx.get('SELECT total_changes() AS n');
        // One plain INSERT OR REPLACE behind a NOT EXISTS, not an UPSERT — it
        // runs on any SQLite, like [NetworkUsageStore]'s update-then-insert —
        // and it sends each body to the database isolate once. The guard
        // skips a key that holds a server's row or this bundle's own; the
        // REPLACE then only ever replaces a row planted from another bundle.
        await tx.executeBatch(
          'INSERT OR REPLACE INTO $_table '
          '(key, etag, content_type, kind, body, size, time) '
          'SELECT ?, ?, ?, ?, ?, 0, ? WHERE NOT EXISTS ('
          'SELECT 1 FROM $_table WHERE key = ? AND '
          '(substr(etag, 1, ${_seedEtagPrefix.length}) <> ? OR etag = ?))',
          [
            for (final row in rows)
              [
                row.url,
                etag,
                contentType,
                _seedKind(row.body),
                row.body,
                now,
                row.url,
                _seedEtagPrefix,
                etag,
              ],
          ],
        );
        final after = await tx.get('SELECT total_changes() AS n');
        return (after['n'] as num).toInt() - (before['n'] as num).toInt();
      });
      for (final row in rows) {
        bytes += row.body.length;
      }
      // Counts every offered body, written or not: the tracker may only ever
      // over-estimate, which costs an early sweep rather than an overrun.
      if (written > 0) await _budget.noteWrite(bytes, written);
      return written;
    } catch (_) {
      return 0;
    }
  }

  static int _seedKind(Uint8List body) =>
      body.isEmpty ? kindBinary : kindBinaryGzip;

  /// Bumps last-used for [url] without reading the body (awaits the flush so
  /// callers that trim by LRU see the updated `time`).
  Future<void> touch(String url) => _touches.touch(url);

  /// Records that the server has just confirmed the JSON entry for [url]
  /// unchanged (a `304`) at [at], calibrated time. Best-effort; a miss or
  /// replacement with a different validator or representation is a no-op.
  ///
  /// Separate from the LRU `time`, which a mere read bumps too: a saved copy
  /// shown offline is labelled with how old it is, and that age runs from the
  /// last time the server vouched for it, not from the last time anyone asked.
  Future<void> markFetched(
    String url,
    DateTime at, {
    required String etag,
  }) async {
    try {
      await _db.execute(
        'UPDATE $_table SET $_fetchedColumn = ? '
        'WHERE key = ? AND etag = ? AND kind = ?',
        [at.millisecondsSinceEpoch, url, etag, kindJson],
      );
    } catch (_) {}
  }

  /// Stores a JSON [body] for [url] under [etag]. Best-effort.
  ///
  /// [fetchedAt] is when the server sent it, calibrated — see [markFetched].
  Future<void> write(
    String url, {
    required String etag,
    required String body,
    String? contentType,
    int size = 0,
    DateTime? fetchedAt,
  }) async {
    try {
      // Light gzip on a worker isolate so large JSON writes don't jank the UI
      // — but only when the body is big enough to be worth the hop. Most JSON
      // responses are a few KB (an EEW list, a report page); spawning an
      // isolate for those cost more than deflating them inline, and the bytes
      // written are identical either way.
      final blob = body.length > _jsonIsolateThreshold
          ? await Isolate.run(() => EtagBodyCodec.gzipJson(body))
          : EtagBodyCodec.gzipJson(body);
      await _insert(
        url,
        etag: etag,
        contentType: contentType,
        kind: kindJson,
        body: blob,
        size: size,
        fetchedAt: fetchedAt,
      );
    } catch (_) {}
  }

  /// Stores [bytes] for [url] under [etag]. Best-effort.
  ///
  /// Compressible payloads (PBF / MVT / PDF / text / …) are gzip-1 on disk when
  /// that shrinks them; entropy-packed formats (WebP / JPEG / …) stay raw.
  Future<void> writeBytes(
    String url, {
    required String etag,
    required Uint8List bytes,
    String? contentType,
    int size = 0,
  }) => writeBytesBatch([
    (url: url, etag: etag, bytes: bytes, contentType: contentType, size: size),
  ]);

  /// Stores many binary entries in **one** transaction. Best-effort.
  ///
  /// The tile write path: a burst of downloaded tiles compresses in a single
  /// isolate hop and lands as one transaction, rather than paying a round-trip
  /// and a maintenance pass per tile.
  Future<void> writeBytesBatch(List<BinaryWrite> writes) async {
    if (writes.isEmpty) return;
    try {
      final encoded = await EtagBodyCodec.encodeBinaryAll(writes);
      final now = _lruStamp();
      await _db.writeTransaction((tx) async {
        for (final row in encoded) {
          await tx.execute(
            'INSERT OR REPLACE INTO $_table '
            '(key, etag, content_type, kind, body, size, time) '
            'VALUES (?, ?, ?, ?, ?, ?, ?)',
            [
              row.url,
              row.etag,
              row.contentType,
              row.kind,
              row.body,
              row.size,
              now,
            ],
          );
        }
      });
      var added = 0;
      for (final row in encoded) {
        added += row.body.length;
      }
      await _budget.noteWrite(added, encoded.length);
    } catch (_) {}
  }

  /// The LRU ordering key: wall time, but never allowed to go backwards.
  ///
  /// `time` is only ever compared with other rows' `time` — it is a sequence
  /// number that happens to be readable as a date. A clock set back (or the
  /// first SNTP sync pulling it back) would stamp fresh writes *older* than
  /// rows already in the table, so eviction would throw away exactly what was
  /// just fetched and keep what nobody has touched in weeks. Monotonicity is
  /// the only property this key actually needs.
  int _lruStamp() {
    // wall-clock: a sequence key, only ever compared with other rows' keys —
    // see above.
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now > _lastStamp) _lastStamp = now;
    return _lastStamp;
  }

  /// Seeded from the table on open, so the guarantee survives a restart.
  int _lastStamp = 0;

  Future<void> _insert(
    String url, {
    required String etag,
    required String? contentType,
    required int kind,
    required Uint8List body,
    required int size,
    DateTime? fetchedAt,
  }) async {
    await _db.execute(
      'INSERT OR REPLACE INTO $_table '
      '(key, etag, content_type, kind, body, size, time, $_fetchedColumn) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        url,
        etag,
        contentType,
        kind,
        body,
        size,
        _lruStamp(),
        fetchedAt?.millisecondsSinceEpoch,
      ],
    );
    await _budget.noteWrite(body.length, 1);
  }

  /// Brings the store back inside its byte budget.
  ///
  /// The budget is normally enforced on write, amortized over a number of
  /// rows — which is right, because a cache only grows when something writes
  /// to it. What that misses is the *carry-over*: a session that ended over
  /// budget (killed mid-tile-batch, or the ceiling lowered between releases)
  /// stays over until 96 more writes happen to occur. On an app left open with
  /// the map closed, that is never. Cheap when already inside the ceiling —
  /// one `SUM(LENGTH(body))` and no deletes.
  Future<void> prune() async {
    try {
      await _touches.flush();
      await _budget.trim();
    } catch (_) {
      // A cache that will not trim is a disk cost, not a fault; every other
      // path in this file swallows the same way.
    }
  }

  /// Deletes every cached entry.
  Future<void> clear() async {
    try {
      await _db.execute('DELETE FROM $_table');
      _budget.reset();
    } catch (_) {}
  }

  /// Shrinks the database file back to its contents (free pages from cleared
  /// rows return to the OS — a body budget of 350 MB does not shrink the file
  /// on its own). Costly: only call after a full [clear], never per-write.
  Future<void> compact() async {
    try {
      await _db.execute('VACUUM');
    } catch (_) {}
  }

  /// Row count and total stored body bytes — for the Debug page.
  Future<EtagCacheStats> stats() async {
    try {
      final row = await _db.get(
        'SELECT COUNT(*) AS c, COALESCE(SUM(LENGTH(body)), 0) AS b FROM $_table',
      );
      return (
        rows: (row['c'] as num).toInt(),
        bytes: (row['b'] as num).toInt(),
      );
    } catch (_) {
      return (rows: 0, bytes: 0);
    }
  }

  Future<Map<String, Object?>?> _queryRow(String url) async {
    final row = await _db.getOptional(
      'SELECT key, etag, content_type, kind, body, size, $_fetchedColumn '
      'FROM $_table WHERE key = ? LIMIT 1',
      [url],
    );
    if (row == null) return null;
    return Map<String, Object?>.of(row);
  }

  void _recordBinaryHit(CachedBytes entry) => _recordBinaryHits(1, entry.size);

  /// Meters [hits] serves worth [saved] wire bytes as one usage event.
  ///
  /// A batch is one call, not one per row: [NetworkUsageStore] flushes on an
  /// event count, so a metered viewport used to write `net_bucket` (and run its
  /// 7-day sweep) several times while answering a single [readBytesBatch]. The
  /// aggregate is the same sum either way.
  void _recordBinaryHits(int hits, int saved) {
    final usage = _usage;
    if (usage == null) return;
    unawaited(usage.record(down: 0, hit: true, saved: saved, count: hits));
  }
}
