/// The values `EtagCacheStore` takes and hands out: cached responses, pending
/// writes, bundled bodies and the size figures of the Debug page.
library;

import 'dart:typed_data';

/// A revalidated JSON entry, already decoded — see [EtagCacheStore.readJson].
class CachedJson {
  const CachedJson({
    required this.etag,
    required this.data,
    required this.size,
    this.fetchedAt,
  });

  final String etag;
  final Object? data;

  /// Wire bytes the original download cost — what a 304 reports as saved.
  final int size;

  /// When the server last confirmed this body (a `200`, or a `304` for a
  /// request that asked to track it) in calibrated time; null for an entry
  /// stored before that was recorded. See [EtagCacheStore.markFetched].
  final DateTime? fetchedAt;
}

/// A cached HTTP response: the server [etag] to revalidate with, the response
/// [body] (the JSON-encoded payload), its [contentType], and [size] — the wire
/// bytes the original download cost (so a `304` can report the traffic saved).
class CachedResponse {
  const CachedResponse({
    required this.etag,
    required this.body,
    this.contentType,
    this.size = 0,
  });

  final String etag;
  final String body;
  final String? contentType;
  final int size;
}

/// A cached binary HTTP response (MVT, WebP, …).
class CachedBytes {
  const CachedBytes({
    required this.etag,
    required this.bytes,
    this.contentType,
    this.size = 0,
  });

  final String etag;
  final Uint8List bytes;
  final String? contentType;
  final int size;
}

/// Row count and stored byte size of the ETag cache (for the Debug page).
typedef EtagCacheStats = ({int rows, int bytes});

/// Decides whether a stored row may answer a read — see
/// [EtagCacheStore.readBytesBatch]'s `accept`.
typedef EntryFilter = bool Function(String url, String etag);

/// One bundled body for [EtagCacheStore.seedBytesBatch]: a gzip member, stored
/// as-is, or empty for a tile the origin has no content for.
typedef SeedWrite = ({String url, Uint8List body});

/// One pending binary write — the unit [EtagCacheStore.writeBytesBatch] takes.
typedef BinaryWrite = ({
  String url,
  String etag,
  Uint8List bytes,
  String? contentType,
  int size,
});
