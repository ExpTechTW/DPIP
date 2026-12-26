/// The `http_cache` table behind `EtagCacheStore`: its name and columns, how it
/// is created and brought up to date, and how its database file is opened.
library;

import 'package:sqlite_async/native.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Table name, columns, creation and migration of the HTTP cache.
abstract final class EtagCacheSchema {
  /// SQLite page-cache size in kibibytes (negative PRAGMA = KiB, not pages).
  static const int defaultPageCacheKiB = 25 * 1024;

  static const String table = 'http_cache';
  static const int kindJson = 0;
  static const int kindBinary = 1;

  /// Binary body stored as gzip-1 of the decoded bytes (PBF / MVT / …).
  static const int kindBinaryGzip = 2;

  /// Bound parameters per `IN (…)` — well under SQLite's variable limit.
  static const readInChunk = 400;

  static const _v2Columns = {
    'key',
    'etag',
    'content_type',
    'kind',
    'body',
    'size',
    'time',
  };

  /// Creates the v2 cache table, dropping an incompatible legacy cache first.
  ///
  /// v1 stored one `value` envelope instead of v2's columnar body. There is no
  /// data migration on purpose: every row is re-fetchable, so a clean drop is
  /// both safer and cheaper than decoding and rewriting hundreds of megabytes.
  static Future<void> createSchema(SqliteDatabase db) async {
    final columns = {
      for (final row in await db.getAll('PRAGMA table_info($table)'))
        if (row['name'] case final String name) name,
    };
    if (columns.isNotEmpty && !columns.containsAll(_v2Columns)) {
      await migrateToV2(db);
      return;
    }
    await _createV2Schema(db);
    // Added to v2 in place rather than by a drop: the column is optional, and
    // throwing away a 350 MB tile cache to gain it would be a poor trade.
    if (columns.isNotEmpty && !columns.contains(fetchedColumn)) {
      await db.execute('ALTER TABLE $table ADD COLUMN $fetchedColumn INTEGER');
    }
  }

  /// When the server last confirmed a JSON body (ms epoch, calibrated time);
  /// NULL for binary rows and for rows written before it existed.
  static const String fetchedColumn = 'fetched';

  static Future<void> _createV2Schema(SqliteDatabase db) async {
    await db.executeMultiple(
      'CREATE TABLE IF NOT EXISTS $table ('
      'key TEXT PRIMARY KEY, '
      'etag TEXT NOT NULL, '
      'content_type TEXT, '
      'kind INTEGER NOT NULL, '
      'body BLOB NOT NULL, '
      'size INTEGER NOT NULL, '
      'time INTEGER NOT NULL, '
      '$fetchedColumn INTEGER);'
      'CREATE INDEX IF NOT EXISTS ${table}_time ON $table(time)',
    );
  }

  /// Connection-level SQLite knobs for hot tile reads.
  ///
  /// sqlite_async opens each pooled connection in its own background isolate,
  /// so per-connection PRAGMAs ride a [NativeSqliteOpenFactory] subclass whose
  /// [NativeSqliteOpenFactory.pragmaStatements] runs inside every opened
  /// connection — not once per database. Call instead of the plain
  /// [SqliteDatabase] constructor when opening this file.
  static SqliteDatabase open({
    required String path,
    int pageCacheKiB = defaultPageCacheKiB,
  }) => SqliteDatabase.withFactory(
    _CacheOpenFactory(
      path: path,
      sqliteOptions: const SqliteOptions(synchronous: SqliteSynchronous.normal),
      pageCacheKiB: pageCacheKiB,
    ),
  );

  /// Migrates v1 (single `value` blob envelope) → v2 columnar schema.
  /// Drops the old table (one-time cold miss) — simpler and safer than parsing
  /// every legacy row on the UI isolate.
  static Future<void> migrateToV2(SqliteDatabase db) async {
    await db.execute('DROP TABLE IF EXISTS $table');
    await _createV2Schema(db);
  }
}

/// Pool factory for the cache file — adds the hot-read PRAGMAs to **every**
/// connection sqlite_async opens (one writer plus up to [SqliteOptions.maxReaders]
/// readers), which is where they belong: `cache_size` and `mmap_size` are
/// per-connection settings, and a tile burst reads through whichever pooled
/// reader picks it up.
base class _CacheOpenFactory extends NativeSqliteOpenFactory {
  _CacheOpenFactory({
    required super.path,
    required super.sqliteOptions,
    required this.pageCacheKiB,
  });

  final int pageCacheKiB;

  @override
  List<String> pragmaStatements(covariant SqliteOpenOptions options) => [
    ...super.pragmaStatements(options),
    // Negative cache_size = kibibytes reserved for the pager (~25 MiB).
    'PRAGMA cache_size = -$pageCacheKiB',
    'PRAGMA mmap_size = ${64 * 1024 * 1024}',
  ];
}
