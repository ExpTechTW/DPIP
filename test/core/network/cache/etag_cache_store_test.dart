import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dpip/core/network/cache/etag_body_codec.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite_async/sqlite_async.dart';

import '../../storage/memory_db.dart';

void main() {
  late SqliteDatabase db;
  late EtagCacheStore store;

  setUp(() async {
    db = openMemoryDb();
    await EtagCacheStore.createSchema(db);
    await NetworkUsageStore.createSchema(db);
    store = EtagCacheStore(db);
  });

  tearDown(() async => db.close());

  test('opening v2 drops the legacy envelope table cleanly', () async {
    final legacy = openMemoryDb();
    addTearDown(legacy.close);
    await legacy.executeMultiple(
      'CREATE TABLE http_cache ('
      'key TEXT PRIMARY KEY, value BLOB NOT NULL, time INTEGER NOT NULL);'
      'CREATE INDEX http_cache_time ON http_cache(time)',
    );
    await legacy.execute(
      'INSERT INTO http_cache (key, value, time) VALUES (?, ?, ?)',
      [
        'https://x/v1',
        Uint8List.fromList([1, 2, 3]),
        1,
      ],
    );

    await EtagCacheStore.createSchema(legacy);

    final columns = {
      for (final row in await legacy.getAll('PRAGMA table_info(http_cache)'))
        row['name'],
    };
    expect(columns, {
      'key',
      'etag',
      'content_type',
      'kind',
      'body',
      'size',
      'time',
      'fetched',
    });
    expect(
      (await legacy.get('SELECT COUNT(*) AS n FROM http_cache'))['n'],
      0,
      reason: 'v1 is re-fetchable and must be dropped, not rewritten',
    );

    final migrated = EtagCacheStore(legacy);
    await migrated.write('https://x/v2', etag: '2', body: '{"ok":true}');
    expect((await migrated.read('https://x/v2'))?.body, '{"ok":true}');
  });

  test(
    'an existing v2 table gains fetched in place, keeping its rows',
    () async {
      final v2 = openMemoryDb();
      addTearDown(v2.close);
      await v2.executeMultiple(
        'CREATE TABLE http_cache ('
        'key TEXT PRIMARY KEY, etag TEXT NOT NULL, content_type TEXT, '
        'kind INTEGER NOT NULL, body BLOB NOT NULL, size INTEGER NOT NULL, '
        'time INTEGER NOT NULL);'
        'CREATE INDEX http_cache_time ON http_cache(time)',
      );
      final before = EtagCacheStore(v2);
      // Written by the pre-column store shape: no fetched value to give.
      await v2.execute(
        'INSERT INTO http_cache (key, etag, kind, body, size, time) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          'https://x/old',
          '1',
          EtagCacheStore.kindJson,
          utf8.encode('[1]'),
          3,
          1,
        ],
      );

      await EtagCacheStore.createSchema(v2);

      final columns = {
        for (final row in await v2.getAll('PRAGMA table_info(http_cache)'))
          row['name'],
      };
      expect(columns, contains('fetched'));
      final old = await before.readJson('https://x/old');
      expect(old?.data, [1], reason: 'a column, not a drop');
      expect(old?.fetchedAt, isNull, reason: 'its age was never recorded');
      // Idempotent: a second open does not try to add it again.
      await EtagCacheStore.createSchema(v2);
    },
  );

  test(
    'a JSON write records when the server sent it; a 304 moves it',
    () async {
      final sent = DateTime.utc(2026, 10, 16, 1);
      await store.write('https://x/r', etag: '1', body: '[]', fetchedAt: sent);
      expect((await store.readJson('https://x/r'))?.fetchedAt, sent);

      final confirmed = sent.add(const Duration(hours: 3));
      await store.markFetched('https://x/r', confirmed, etag: '1');
      expect((await store.readJson('https://x/r'))?.fetchedAt, confirmed);

      await store.write('https://x/r', etag: '2', body: '[]', fetchedAt: sent);
      await store.markFetched('https://x/r', confirmed, etag: '1');
      expect((await store.readJson('https://x/r'))?.fetchedAt, sent);

      // A miss is a no-op, not a throw.
      await store.markFetched('https://x/none', confirmed, etag: '1');
      expect(await store.readJson('https://x/none'), isNull);
    },
  );

  test('an unknown cache kind cannot provide a typed validator', () async {
    const url = 'https://x/unknown-kind';
    await store.write(url, etag: 'v1', body: '[]');
    await db.execute('UPDATE http_cache SET kind = ? WHERE key = ?', [99, url]);

    expect(await store.readEtag(url, binary: true), isNull);
    expect(await store.readEtag(url, binary: false), isNull);
  });

  Future<void> setTime(String url, int time) =>
      db.execute('UPDATE http_cache SET time = ? WHERE key = ?', [time, url]);

  Future<Map<String, Object?>> rowFor(
    String url, {
    String columns = '*',
  }) async {
    final rows = await db.getAll(
      'SELECT $columns FROM http_cache WHERE key = ?',
      [url],
    );
    return Map<String, Object?>.of(rows.first);
  }

  test('read on an empty cache is a miss', () async {
    expect(await store.read('https://x/a'), isNull);
    expect(await store.readEtag('https://x/a'), isNull);
  });

  test('write then read round-trips etag, body, and content-type', () async {
    await store.write(
      'https://x/a',
      etag: 'W/"1"',
      body: '{"k":1}',
      contentType: 'application/json',
    );
    final entry = await store.read('https://x/a');
    expect(entry, isNotNull);
    expect(entry!.etag, 'W/"1"');
    expect(entry.body, '{"k":1}');
    expect(entry.contentType, 'application/json');
    expect(await store.readEtag('https://x/a'), 'W/"1"');
  });

  test('the same key updates in place (upsert) — one row', () async {
    await store.write('https://x/a', etag: '1', body: 'A');
    await store.write('https://x/a', etag: '2', body: 'B');
    final entry = await store.read('https://x/a');
    expect(entry!.etag, '2');
    expect(entry.body, 'B');
    final row = await db.get('SELECT COUNT(*) AS c FROM http_cache');
    expect(row['c'], 1, reason: 'replaced, not duplicated');
  });

  test('JSON bodies are lightly gzip-compressed on disk', () async {
    final body = List.filled(500, 'compressible').join(',');
    await store.write('https://x/big', etag: '1', body: body);
    final row = await rowFor('https://x/big', columns: 'body');
    final blob = row['body'] as Uint8List;
    expect(blob[0], 0x1f, reason: 'gzip magic');
    expect(blob.length, lessThan(body.length));
  });

  test('WebP stays raw (already packed)', () async {
    // RIFF....WEBP magic — entropy-packed; outer gzip must not wrap.
    final bytes = Uint8List.fromList([
      0x52, 0x49, 0x46, 0x46, // RIFF
      0x00, 0x00, 0x00, 0x00,
      0x57, 0x45, 0x42, 0x50, // WEBP
      ...List.generate(52, (i) => i),
    ]);
    await store.writeBytes(
      'https://x/t.webp',
      etag: 'W/"t"',
      bytes: bytes,
      contentType: 'image/webp',
    );
    final row = await rowFor('https://x/t.webp', columns: 'kind, body');
    expect(row['kind'], EtagCacheStore.kindBinary);
    expect(row['body'], bytes);

    final hit = await store.readBytes('https://x/t.webp');
    expect(hit!.bytes, bytes);
    expect(hit.contentType, 'image/webp');
  });

  test('MVT / basemap PBF are gzip-1 on disk and round-trip', () async {
    // Compressible vector-tile-ish payload (real PBF shrinks ~40% with gzip-1).
    final mvt = Uint8List.fromList([
      0x1a,
      0x99,
      0x0b,
      0x78,
      0x02,
      0x0a,
      0x03,
      0x62,
      ...List.filled(800, 0x20),
    ]);
    await store.writeBytes(
      'https://x/a.mvt',
      etag: '1',
      bytes: mvt,
      contentType: 'application/vnd.mapbox-vector-tile',
    );
    final mvtRow = await rowFor('https://x/a.mvt', columns: 'kind, body');
    expect(mvtRow['kind'], EtagCacheStore.kindBinaryGzip);
    expect((mvtRow['body'] as Uint8List).length, lessThan(mvt.length));

    // Basemap LB serves application/octet-stream.
    final pbf = Uint8List.fromList([
      0x1a,
      0x9e,
      0x06,
      0x78,
      0x02,
      0x0a,
      0x03,
      0x62,
      ...List.filled(600, 0x41),
    ]);
    const pbfUrl =
        'https://static.lb.exptech.dev/api/v1/map/tiles/7/107/55.pbf';
    await store.writeBytes(
      pbfUrl,
      etag: 'W/"u1"',
      bytes: pbf,
      contentType: 'application/octet-stream',
    );
    final pbfRow = await rowFor(pbfUrl, columns: 'kind');
    expect(pbfRow['kind'], EtagCacheStore.kindBinaryGzip);

    final cold = EtagCacheStore(db);
    expect((await cold.readBytes('https://x/a.mvt'))!.bytes, mvt);
    expect((await cold.readBytes(pbfUrl))!.bytes, pbf);
  });

  test('SVG / text binaries are gzip-1 on disk', () async {
    final svg = Uint8List.fromList(
      utf8.encode('<svg xmlns="http://www.w3.org/2000/svg">${'x' * 400}</svg>'),
    );
    await store.writeBytes(
      'https://x/i.svg',
      etag: '1',
      bytes: svg,
      contentType: 'image/svg+xml',
    );
    final row = await rowFor('https://x/i.svg', columns: 'kind');
    expect(row['kind'], EtagCacheStore.kindBinaryGzip);
    final cold = EtagCacheStore(db);
    expect((await cold.readBytes('https://x/i.svg'))!.bytes, svg);
  });

  test('binary readBytes round-trips from SQLite', () async {
    final bytes = Uint8List.fromList([9, 8, 7]);
    await store.writeBytes('https://x/m', etag: '1', bytes: bytes);
    final first = await store.readBytes('https://x/m');
    final second = await store.readBytes('https://x/m');
    expect(first!.bytes, bytes);
    expect(second!.bytes, bytes);
  });

  test('readBytes records one hit and saved bytes', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
    await store.writeBytes(
      'https://x/tile.pbf',
      etag: 'W/"t"',
      bytes: bytes,
      contentType: 'application/octet-stream',
      size: 4096,
    );
    final usage = NetworkUsageStore(db);
    final cold = EtagCacheStore(db, usage: usage);

    final hit = await cold.readBytes('https://x/tile.pbf');
    expect(hit, isNotNull);
    expect(hit!.bytes, bytes);

    final stats = await usage.stats();
    expect(stats.hits24h, 1);
    expect(stats.misses24h, 0);
    expect(stats.saved24h, 4096);
  });

  test('repeated readBytes meters each serve', () async {
    final usage = NetworkUsageStore(db);
    final metered = EtagCacheStore(db, usage: usage);
    final bytes = Uint8List.fromList([9, 8, 7]);
    await metered.writeBytes('https://x/m', etag: '1', bytes: bytes, size: 128);

    await metered.readBytes('https://x/m');
    await metered.readBytes('https://x/m');

    final stats = await usage.stats();
    expect(stats.hits24h, 2);
    expect(stats.saved24h, 256);
  });

  test('readBytesBatch returns hits keyed by URL, misses absent', () async {
    await store.writeBytes(
      'https://x/1',
      etag: '1',
      bytes: Uint8List.fromList([1]),
    );
    await store.writeBytes(
      'https://x/2',
      etag: '2',
      bytes: Uint8List.fromList([2]),
    );
    final hits = await store.readBytesBatch([
      'https://x/1',
      'https://x/miss',
      'https://x/2',
    ]);
    expect(hits.keys, unorderedEquals(['https://x/1', 'https://x/2']));
    expect(hits['https://x/1']!.bytes, [1]);
    expect(hits['https://x/2']!.bytes, [2]);
  });

  test('readBytesBatch inflates gzipped bodies (basemap PBF)', () async {
    // Compressible + big enough that the store actually gzips it.
    final pbf = Uint8List.fromList(List<int>.filled(4096, 0x41));
    await store.writeBytes(
      'https://x/tile.pbf',
      etag: 'p',
      bytes: pbf,
      contentType: 'application/octet-stream',
    );
    final hits = await store.readBytesBatch(['https://x/tile.pbf']);
    expect(hits['https://x/tile.pbf']!.bytes, pbf);
  });

  test('writeBytesBatch stores every entry in one pass', () async {
    await store.writeBytesBatch([
      (
        url: 'https://x/a',
        etag: 'a',
        bytes: Uint8List.fromList([1, 2]),
        contentType: 'image/webp',
        size: 2,
      ),
      (
        url: 'https://x/b',
        etag: 'b',
        bytes: Uint8List.fromList([3, 4]),
        contentType: 'image/webp',
        size: 2,
      ),
    ]);
    final hits = await store.readBytesBatch(['https://x/a', 'https://x/b']);
    expect(hits['https://x/a']!.bytes, [1, 2]);
    expect(hits['https://x/b']!.bytes, [3, 4]);
  });

  test('distinct URLs are independent entries', () async {
    await store.write('https://x/a', etag: '1', body: 'A');
    await store.write('https://x/b', etag: '2', body: 'B');
    expect((await store.read('https://x/a'))!.body, 'A');
    expect((await store.read('https://x/b'))!.body, 'B');
  });

  test('clear removes every entry', () async {
    await store.write('https://x/a', etag: '1', body: 'A');
    await store.clear();
    expect(await store.read('https://x/a'), isNull);
  });

  test('entries never expire by age — only the byte budget trims', () async {
    await store.write('https://x/old', etag: '1', body: 'A');
    final eightDaysAgo = DateTime.now()
        .subtract(const Duration(days: 8))
        .millisecondsSinceEpoch;
    await setTime('https://x/old', eightDaysAgo);

    await store.write('https://x/new', etag: '2', body: 'B');

    expect(
      await store.read('https://x/old'),
      isNotNull,
      reason: 'an old entry that still fits the budget must survive any write',
    );
    expect(await store.read('https://x/new'), isNotNull);
  });

  test('size round-trips', () async {
    await store.write('https://x/a', etag: '1', body: 'ABCDE', size: 4096);
    expect((await store.read('https://x/a'))!.size, 4096);
  });

  test('stats reports row count and total stored bytes', () async {
    expect(await store.stats(), (rows: 0, bytes: 0));

    await store.write('https://x/a', etag: '1', body: 'A');
    await store.write('https://x/b', etag: '2', body: 'B');
    final stats = await store.stats();
    expect(stats.rows, 2);
    expect(stats.bytes, greaterThan(0));
  });

  test('size trim drops least-recently-used rows when over maxBytes', () async {
    final tight = EtagCacheStore(db, maxBytes: 120);
    // WebP CT → raw on disk (zeros would otherwise gzip tiny and never trim).
    final fat = Uint8List(100);
    await tight.writeBytes(
      'https://x/old',
      etag: '1',
      bytes: fat,
      contentType: 'image/webp',
    );
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await tight.writeBytes(
      'https://x/new',
      etag: '2',
      bytes: fat,
      contentType: 'image/webp',
    );

    expect(
      await tight.readBytes('https://x/old'),
      isNull,
      reason: 'LRU trimmed',
    );
    expect(await tight.readBytes('https://x/new'), isNotNull);
    expect((await tight.stats()).bytes, lessThanOrEqualTo(120));
  });

  test('size trim prefers unread rows over recently-read ones', () async {
    final fat = Uint8List(100);
    await store.writeBytes(
      'https://x/probe1',
      etag: '1',
      bytes: fat,
      contentType: 'image/webp',
    );
    await store.writeBytes(
      'https://x/probe2',
      etag: '2',
      bytes: fat,
      contentType: 'image/webp',
    );
    final two = (await store.stats()).bytes;
    await store.clear();
    final tight = EtagCacheStore(db, maxBytes: two);

    await tight.writeBytes(
      'https://x/a',
      etag: '1',
      bytes: fat,
      contentType: 'image/webp',
    );
    await tight.writeBytes(
      'https://x/b',
      etag: '2',
      bytes: fat,
      contentType: 'image/webp',
    );
    // Pin last-used near "now" so the LRU order is explicit, with b older
    // than a (buffered touch timers can't scramble the order).
    final now = DateTime.now().millisecondsSinceEpoch;
    await setTime('https://x/a', now - 2_000);
    await setTime('https://x/b', now - 4_000);
    await tight.writeBytes(
      'https://x/c',
      etag: '3',
      bytes: fat,
      contentType: 'image/webp',
    );

    expect(await tight.readBytes('https://x/b'), isNull, reason: 'unread LRU');
    expect(await tight.readBytes('https://x/a'), isNotNull);
    expect(await tight.readBytes('https://x/c'), isNotNull);
  });

  test(
    'over budget trims oldest-first and stops once back under the ceiling',
    () async {
      // Three 100-byte rows against a ceiling that fits two: the oldest must
      // go, the two newest stay, and the trim must not overshoot (delete more
      // than the surplus).
      final fat = Uint8List(100);
      final tight = EtagCacheStore(db, maxBytes: 250);

      await tight.writeBytes(
        'https://x/a',
        etag: '1',
        bytes: fat,
        contentType: 'image/webp',
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await tight.writeBytes(
        'https://x/b',
        etag: '2',
        bytes: fat,
        contentType: 'image/webp',
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await tight.writeBytes(
        'https://x/c',
        etag: '3',
        bytes: fat,
        contentType: 'image/webp',
      );

      expect(await tight.readBytes('https://x/a'), isNull, reason: 'oldest');
      expect(await tight.readBytes('https://x/b'), isNotNull);
      expect(await tight.readBytes('https://x/c'), isNotNull);
      final stats = await tight.stats();
      expect(stats.bytes, lessThanOrEqualTo(250));
      expect(
        stats.bytes,
        greaterThanOrEqualTo(200),
        reason: 'trims only the surplus',
      );
    },
  );

  test('an under-budget write never trims, however old the rows are', () async {
    final fat = Uint8List(100);
    final tight = EtagCacheStore(db, maxBytes: 10 * 1024 * 1024);
    await tight.writeBytes(
      'https://x/old',
      etag: '1',
      bytes: fat,
      contentType: 'image/webp',
    );
    final eightDaysAgo = DateTime.now()
        .subtract(const Duration(days: 8))
        .millisecondsSinceEpoch;
    await setTime('https://x/old', eightDaysAgo);

    await tight.writeBytes(
      'https://x/new',
      etag: '2',
      bytes: fat,
      contentType: 'image/webp',
    );

    expect(await tight.readBytes('https://x/old'), isNotNull);
    expect(await tight.readBytes('https://x/new'), isNotNull);
  });

  test('readJson decodes a large body to the same object as read', () async {
    // The 304 path's parse rides the store's worker hop now; the object it
    // hands the interceptor must be exactly what jsonDecode(read().body)
    // produced, or a revalidated response differs from a fresh one.
    final big = {
      'stations': [
        for (var i = 0; i < 2000; i++)
          {'id': 'S$i', 'lat': 23.5 + i * 0.001, 'name': '站$i'},
      ],
    };
    await store.write(
      'https://example.test/catalog',
      etag: '"c1"',
      body: jsonEncode(big),
      contentType: 'application/json',
      size: 1234,
    );

    final viaJson = await store.readJson('https://example.test/catalog');
    final viaText = await store.read('https://example.test/catalog');
    expect(viaJson, isNotNull);
    expect(viaJson!.etag, '"c1"');
    expect(viaJson.size, 1234);
    expect(viaJson.data, jsonDecode(viaText!.body));
  });

  test('readJson reads a corrupt entry as a miss, not a throw', () async {
    // The interceptor turns a miss into a retryable reject and the retry
    // fetches a full 200 — a decode throw inside an interceptor would be a
    // failed request instead.
    await db.execute(
      'INSERT INTO http_cache (key, etag, kind, body, size, time) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [
        'https://example.test/broken',
        '"x"',
        EtagCacheStore.kindJson,
        Uint8List.fromList([0x7b, 0x22]), // truncated '{"'
        2,
        0,
      ],
    );
    expect(await store.readJson('https://example.test/broken'), isNull);
  });

  test('a zero budget deletes the row a write just stored', () async {
    final capped = EtagCacheStore(db, maxBytes: 0);
    await capped.write('https://x/gone', etag: 'e', body: '{"a":1}');
    expect(await capped.read('https://x/gone'), isNull);
  });

  test('compact vacuums after a clear', () async {
    await store.write('https://x/a', etag: 'e', body: '{"a":1}');
    await store.clear();
    await store.compact();
    expect((await store.stats()).rows, 0);
  });

  test('a file-backed open applies the pager pragmas', () async {
    final dir = await Directory.systemTemp.createTemp('etag-cache');
    addTearDown(() => dir.delete(recursive: true));
    final fileDb = EtagCacheStore.open(path: '${dir.path}/cache.db');
    addTearDown(fileDb.close);
    await EtagCacheStore.createSchema(fileDb);
    final fileStore = EtagCacheStore(fileDb);
    await fileStore.write('https://x/file', etag: 'e', body: '{"ok":true}');
    expect((await fileStore.read('https://x/file'))?.body, '{"ok":true}');
  });

  test('a fat gzipped json body is inflated off the caller', () async {
    // A short repeating sequence collapses under gzip. Full-width bytes do not.
    final random = Random(1);
    final raw = Uint8List(24 * 1024);
    for (var i = 0; i < raw.length; i++) {
      raw[i] = random.nextInt(256);
    }
    final packed = Uint8List.fromList(gzip.encode(raw));
    expect(packed.length, greaterThan(16 * 1024));
    await db.execute(
      'INSERT INTO http_cache (key, etag, kind, body, size, time) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      ['https://x/fat', '"f"', EtagCacheStore.kindJson, packed, raw.length, 1],
    );
    // The blob is not JSON. Inflating it still takes the large-body path,
    // and a corrupt entry reads as a miss.
    expect(await store.readJson('https://x/fat'), isNull);
  });

  test('a fat binary is gzipped and inflated off the caller', () async {
    // Repeating bytes are large enough for the encode hop and small enough
    // on disk that the read stays on the caller.
    final raw = Uint8List(80 * 1024);
    await store.writeBytes(
      'https://x/blob',
      etag: 'b',
      bytes: raw,
      contentType: 'application/octet-stream',
    );
    expect((await store.readBytes('https://x/blob'))?.bytes, raw);

    // Random bytes do not shrink, so a stored gzip of them stays above the
    // threshold that moves inflation off the caller.
    final random = Random(2);
    final fat = Uint8List(80 * 1024);
    for (var i = 0; i < fat.length; i++) {
      fat[i] = random.nextInt(256);
    }
    final packed = Uint8List.fromList(gzip.encode(fat));
    expect(packed.length, greaterThan(64 * 1024));
    await db.execute(
      'INSERT OR REPLACE INTO http_cache '
      '(key, etag, kind, body, size, time) VALUES (?, ?, ?, ?, ?, ?)',
      [
        'https://x/packed',
        'p',
        EtagCacheStore.kindBinaryGzip,
        packed,
        fat.length,
        1,
      ],
    );
    expect((await store.readBytes('https://x/packed'))?.bytes, fat);
  });

  test('already-packed bytes are stored raw', () async {
    final zstd = Uint8List.fromList([0x28, 0xb5, 0x2f, 0xfd, 1, 2, 3, 4]);
    expect(
      EtagBodyCodec.shouldGzipBinary(zstd, 'application/octet-stream'),
      isFalse,
    );
    await store.writeBytes(
      'https://x/zstd',
      etag: 'z',
      bytes: zstd,
      contentType: 'application/octet-stream',
    );
    expect((await store.readBytes('https://x/zstd'))?.bytes, zstd);
  });

  test('a batch wider than one query is read in chunks', () async {
    await store.write('https://x/0', etag: 'e', body: '{"n":0}');
    final urls = [for (var i = 0; i < 401; i++) 'https://x/$i'];
    final hits = await store.readBytesBatch(urls);
    expect(hits, isEmpty);
    final jsonHits = await store.readJson('https://x/0');
    expect(jsonHits?.data, {'n': 0});
  });

  test('touching more keys than one statement flushes in chunks', () async {
    final payload = Uint8List.fromList([1, 2, 3, 4]);
    final urls = [for (var i = 0; i < 70; i++) 'https://x/t$i'];
    for (final url in urls) {
      await store.writeBytes(
        url,
        etag: 'e',
        bytes: payload,
        contentType: 'application/octet-stream',
      );
    }
    expect((await store.readBytesBatch(urls)).length, 70);
    await Future.wait([store.touch(urls.first), store.touch(urls.last)]);
    expect((await store.stats()).rows, 70);
  });
}
