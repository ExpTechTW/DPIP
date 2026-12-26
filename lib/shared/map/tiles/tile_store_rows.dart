/// Tile rows of the app's HTTP store: which URLs have one, how a batch is read,
/// and what a row looks like as a native tile.
library;

import 'package:dpip/core/network/cache/etag_cache_policy.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/region/tile_hosts.dart';
import 'package:dpip/shared/map/tiles/raster_placeholder_repair.dart';
import 'package:dpip/shared/map/tiles/tile_url.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:maplibre_gl/maplibre_gl.dart';

/// Memoised per frame directory: [TileMemoryMirror.warm] and
/// [TileMemoryMirror.residentUrls] gate every URL they are handed through
/// this, and a settled fill hands over 12k+ — each paid a `Uri.tryParse`, a
/// `toString` and ten substring searches for an answer its `z/x/y` siblings had
/// already established.
///
/// Exact, because a plain `z/x/y.ext` tail cannot change the answer: the
/// parse succeeds or fails on the scheme and authority, which the tail is
/// not part of, and every marker in [EtagCachePolicy.immutableAssetMarkers]
/// ends in a letter followed by `/` — something a run of decimal digits can
/// neither contain nor complete. Both halves are pinned by
/// `tile_url_test.dart`.
final TileUrlMemo<bool> _storableTileMemo = TileUrlMemo(parseStorableTileUrl);

/// Whether the store keeps the body behind [url] for good.
bool isStorableTileUrl(String url) => _storableTileMemo(url);

/// [isStorableTileUrl] without the memo — the reference the memo must match.
@visibleForTesting
bool parseStorableTileUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && EtagCachePolicy.isImmutableTile(uri);
}

/// Accepts the rows a download wrote, never one planted from the bundle.
bool isDownloadedRow(String _, String etag) => !EtagCacheStore.isSeedEtag(etag);

/// Accepts only the rows planted from the bundled basemap.
bool isPlantedRow(String _, String etag) => EtagCacheStore.isSeedEtag(etag);

/// [EtagCacheStore.readBytesBatch] for tile URLs: each row is looked up
/// under its [tileCacheKey] and handed back under the URL asked for, which
/// is the one native and the warm path have to keep.
Future<Map<String, CachedBytes>> readTileRows(
  EtagCacheStore store,
  List<String> urls, {
  bool touch = true,
  EntryFilter? accept,
}) async {
  // Each key holds the one URL that maps to it, and becomes a list only
  // when a second does — the same tile named on two region hosts in one
  // batch. A list per URL was an allocation per tile on every demand and
  // every warm chunk, and a settled fill names some 12k of them.
  final urlsByKey = <String, Object>{};
  for (final url in urls) {
    final key = tileCacheKey(url);
    switch (urlsByKey[key]) {
      case null:
        urlsByKey[key] = url;
      case final List<String> held:
        held.add(url);
      case final String held:
        urlsByKey[key] = <String>[held, url];
    }
  }
  final rows = await store.readBytesBatch(
    urlsByKey.keys.toList(growable: false),
    touch: touch,
    accept: accept,
  );
  if (rows.isEmpty) return const {};
  final out = <String, CachedBytes>{};
  for (final row in rows.entries) {
    switch (urlsByKey[row.key]) {
      case final String url:
        out[url] = row.value;
      case final List<String> held:
        for (final url in held) {
          out[url] = row.value;
        }
    }
  }
  return out;
}

/// [entry] as the tile native takes under [url], a broken placeholder repaired.
MapLibreTile tileFromRow(String url, CachedBytes entry) {
  final payload = repairRasterPlaceholder(entry.bytes, entry.contentType);
  return MapLibreTile(
    url: url,
    data: payload.bytes,
    contentType: payload.contentType,
    etag: entry.etag,
  );
}

int totalTileBytes(Iterable<MapLibreTile> tiles) =>
    tiles.fold(0, (sum, tile) => sum + tile.data.length);

int totalRowBytes(Iterable<CachedBytes> entries) =>
    entries.fold(0, (sum, entry) => sum + entry.bytes.length);
