/// What the ETag cache may hold, under which key, and which tag stands for it:
/// the rules [EtagCachePolicy] decides from a request alone, before any store
/// or network is involved.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/region/tile_hosts.dart';

/// The request-side rules of `EtagInterceptor`.
abstract final class EtagCachePolicy {
  /// Whether a request may enter the store.
  ///
  /// GET is the default cacheable verb; POST is only cached for status-exptech
  /// dashboards, whose query body is a constant baked into the client and whose
  /// URL therefore pins the result — content-addressed, like an immutable tile.
  ///
  /// [uri] is the request's resolved URI, parsed **once** by the caller.
  /// `RequestOptions.uri` is a getter that re-runs `Uri.parse` (plus a regex
  /// and `normalizePath`) on every read, and each hook of the interceptor used
  /// to read it three or four times — per tile, in a viewport of dozens.
  /// Threading one parsed value through is the same URI every time.
  static bool isCacheable(RequestOptions o, Uri uri) {
    final method = o.method.toUpperCase();
    if (method == 'GET') {
      return o.responseType != ResponseType.stream &&
          !isUncacheablePath(uri.path);
    }
    if (method == 'POST') {
      return uri.host == 'status.exptech.dev' &&
          o.responseType != ResponseType.stream;
    }
    return false;
  }

  /// Paths that must never enter the ETag store (live / unique / personal).
  static bool isUncacheablePath(String path) {
    if (path == ApiPaths.eew) return true;
    // The station directory keeps its own ETag in the durable store, which has
    // to see the 304 itself — this cache would answer it with a 200 first.
    if (path == ApiPaths.tremStations) return true;
    // An ML model: 14.7 MB inflated, kept compressed by its own store — a copy
    // here would only push the map's tiles out of the byte budget.
    if (path.endsWith('.onnx')) return true;
    if (path.startsWith(ApiPaths.location)) return true;
    // getNotify + setNotify — token-keyed, must not stick in SQLite.
    return path.startsWith(ApiPaths.notify);
  }

  /// Whether [o] asks for bytes rather than decoded JSON.
  static bool isBytes(RequestOptions o) => o.responseType == ResponseType.bytes;

  /// The store key for a request to [url] ([uri] parsed): a content-addressed
  /// tile's [tileCacheKey], so the same tile from either region host is one
  /// row, and the URL itself for anything else — a response revalidated by
  /// ETag keeps its own row, since each region's server mints its own
  /// validators. Every read and write of the interceptor goes through this, so
  /// a lookup always asks for the key its row was written under.
  static String rowKey(RequestOptions o, Uri uri, String url) =>
      isBytes(o) && isImmutableTile(uri) ? tileCacheKey(url) : url;

  /// Basemap and OSM vector tiles on the LB static hosts (no server ETag).
  ///
  /// Judged on the URL's [tileCacheKey], so it holds for whichever
  /// `static.lb-<region>` host the style names and for the bare
  /// `static.lb.exptech.dev` every one of them is stored under — the name the
  /// rows written before the style named a region already hold.
  static bool isBasemapPbf(Uri uri) =>
      tileCacheKey(uri.toString()).startsWith('$lbStaticKeyOrigin/') &&
      (uri.path.contains(ApiPaths.mapTilesV1) ||
          uri.path.contains(ApiPaths.mapOsmV1)) &&
      uri.path.endsWith('.pbf');

  /// URL fragments marking a **content-addressed** asset: the URL fully
  /// determines the bytes, so a local hit is served without revalidating (a new
  /// radar frame, or a new glyph range, is a new URL).
  ///
  /// The single source of truth for what this app caches. [isImmutableTile]
  /// gates the Dio path with it, and `MapTileCache` hands the same list to
  /// MapLibre's native intercept — one list, so the two can never drift into a
  /// URL that native keeps asking about and Dart never stores.
  ///
  /// Glyphs are here so **every** byte the map costs lands in one store with one
  /// eviction policy and one traffic total. They used to be cached only by
  /// MapLibre's own ambient database, which meant they were invisible to the
  /// app's usage accounting.
  static const List<String> immutableAssetMarkers = [
    ApiPaths.mapTilesV1, // basemap vector tiles
    ApiPaths.mapOsmV1, // detailed Taiwan street/building vector tiles
    ApiPaths.mapTerrainV1, // terrain vector tiles
    '${ApiPaths.tiles}/radar/',
    '${ApiPaths.tiles}/satellite/',
    '${ApiPaths.tiles}/wind/',
    '${ApiPaths.dpm}/',
    '/gh/exptechtw/map-assets/', // glyph PBFs (jsDelivr)
    'avatars.githubusercontent.com/', // contributor avatars (content-addressed)
    'scweb.cwa.gov.tw/', // CWA report image (filename embeds origin time)
  ];

  /// Whether [uri] names a content-addressed asset — see
  /// [immutableAssetMarkers].
  static bool isImmutableTile(Uri uri) {
    final url = uri.toString();
    for (final marker in immutableAssetMarkers) {
      if (url.contains(marker)) return true;
    }
    return false;
  }

  /// Stable weak ETag derived from the request URL's [tileCacheKey]
  /// (FNV-1a 64-bit), so a tile carries one tag whichever region host served
  /// it.
  static String etagFromUrl(Uri uri) {
    const offset = 0xcbf29ce484222325;
    const prime = 0x100000001b3;
    var hash = offset;
    for (final unit in utf8.encode(tileCacheKey(uri.toString()))) {
      hash ^= unit;
      hash = (hash * prime) & 0xFFFFFFFFFFFFFFFF;
    }
    return 'W/"u${hash.toRadixString(16)}"';
  }

  /// Whether [etag] is one [etagFromUrl] made — never sent to an origin, which
  /// does not know it.
  static bool isUrlHashEtag(String etag) => etag.startsWith('W/"u');

  static final _entityTag = RegExp(r'(?:W/)?"[\x21\x23-\x7e\x80-\xff]*"');

  /// Require one HTTP entity-tag before treating it as a validator. In
  /// particular, a wildcard could revalidate an unrelated cached body.
  static bool isEntityTag(String value) =>
      _entityTag.matchAsPrefix(value)?.end == value.length;

  /// [etag] as `If-None-Match` compares it: a GET uses weak comparison, where
  /// W/"tag" and "tag" match.
  static String weakTag(String etag) =>
      etag.startsWith('W/') ? etag.substring(2) : etag;
}
