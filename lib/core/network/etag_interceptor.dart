import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/cache/stale_if_error.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/network/region/tile_hosts.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Throws a FormatException if the original body is unsuitable for caching.
typedef ByteCacheValidator = void Function(Uint8List);

/// Dio interceptor implementing HTTP ETag revalidation against an
/// [EtagCacheStore].
///
/// - **Request:** for a cacheable GET, attaches `If-None-Match` from the cached
///   entry so the server can answer `304 Not Modified` instead of resending.
/// - **Response 304:** rewrites the empty 304 into a `200` carrying the cached
///   body, so callers above never see a 304 and get the data for free.
/// - **Response 200 + ETag:** stores the body keyed by URL (JSON gzip-1;
///   binary gzip-1 when it shrinks — PBF/MVT yes, WebP no).
///
/// **Immutable tiles** (basemap PBF / radar / satellite / cycle-pinned wind /
/// DPM — frame or z/x/y in the path) are **URL-addressed**: local hit → serve,
/// no `If-None-Match`. They are stored under [tileCacheKey], so the same tile
/// fetched from either region host is one row.
/// A `200` is always stored under a synthetic [etagFromUrl] (server ETag is
/// ignored — the URL already pins the content). Basemap `404` is negatively
/// cached (empty + [negativeTileEtag]); radar/sat/DPM 404s are not. A row the
/// app planted from its bundled basemap ([EtagCacheStore.isSeedEtag]) is not
/// a local hit: the request goes out and a `200` (or a basemap `404`) replaces
/// the row.
///
/// For everything else, **ETag is the only validator** — `Cache-Control` /
/// `no-store` are ignored; a `200` without an ETag is not written. Streaming
/// (SSE) is skipped. High-churn / unique-URL GETs (EEW, device location,
/// notify) are never cached, and neither is the seismic station directory,
/// whose ETag lives in its own durable store. Requires Dio `validateStatus` to
/// accept 304 (set in `createDio`).
class EtagInterceptor extends Interceptor {
  EtagInterceptor(this._store, {this._usage});

  final EtagCacheStore? _store;

  /// Optional traffic accounting: records downloaded bytes, cache misses, and
  /// JSON `304` hits. Binary serves (immutable tile / binary `304`) are metered
  /// inside [EtagCacheStore.readBytes] so memory + SQLite→memory count once.
  final NetworkUsageStore? _usage;

  /// Synthetic ETag for a cached immutable-tile `404` (empty body).
  static const String negativeTileEtag = 'W/"404"';

  /// Request opt-in for JSON that must be returned and cached as source bytes.
  static const String validateJsonBytesKey = 'dpip.validateJsonBytes';

  static const String validateCacheBodyKey = 'dpip.validateCacheBody';
  static const String revalidatedBytesKey = 'dpip.revalidatedBytes';
  static const String _conditionalBytesKey = 'dpip.conditionalBytes';

  static final _entityTag = RegExp(r'(?:W/)?"[\x21\x23-\x7e\x80-\xff]*"');

  /// Require one HTTP entity-tag before treating it as a validator. In
  /// particular, a wildcard could revalidate an unrelated cached body.
  static bool isEntityTag(String value) =>
      _entityTag.matchAsPrefix(value)?.end == value.length;

  static bool _acceptBytes(ByteCacheValidator validate, Uint8List bytes) {
    try {
      validate(bytes);
      return true;
    } on FormatException {
      return false;
    }
  }

  // GET/If-None-Match uses weak comparison: W/"tag" and "tag" match.
  static String _weakTag(String etag) =>
      etag.startsWith('W/') ? etag.substring(2) : etag;

  /// Whether a request may enter the store.
  ///
  /// GET is the default cacheable verb; POST is only cached for status-exptech
  /// dashboards, whose query body is a constant baked into the client and whose
  /// URL therefore pins the result — content-addressed, like an immutable tile.
  ///
  /// [uri] is the request's resolved URI, parsed **once** by the caller.
  /// `RequestOptions.uri` is a getter that re-runs `Uri.parse` (plus a regex
  /// and `normalizePath`) on every read, and each hook below used to read it
  /// three or four times — per tile, in a viewport of dozens. Threading one
  /// parsed value through is the same URI every time.
  static bool _cacheable(RequestOptions o, Uri uri) {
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

  static bool _isBytes(RequestOptions o) =>
      o.responseType == ResponseType.bytes;

  /// The store key for a request to [url] ([uri] parsed): a content-addressed
  /// tile's [tileCacheKey], so the same tile from either region host is one
  /// row, and the URL itself for anything else — a response revalidated by
  /// ETag keeps its own row, since each region's server mints its own
  /// validators. Every read and write below goes through this, so a lookup
  /// always asks for the key its row was written under.
  static String _rowKey(RequestOptions o, Uri uri, String url) =>
      _isBytes(o) && isImmutableTile(uri) ? tileCacheKey(url) : url;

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
  /// gates the Dio path with it, and [MapTileCache] hands the same list to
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

  static bool _isUrlHashEtag(String etag) => etag.startsWith('W/"u');

  static bool _notSeed(String _, String etag) =>
      !EtagCacheStore.isSeedEtag(etag);

  /// Best-effort transferred-byte estimate: the server's `Content-Length` when
  /// present (the compressed wire size), else the decoded body length (an upper
  /// bound — the platform strips Content-Length when it transparently gunzips).
  ///
  /// [encoded] hands over an already-serialised JSON body so the fallback
  /// counts it (UTF-8, bit-identical metering) without encoding again.
  static int _downBytes(Response<dynamic> response, {String? encoded}) {
    final length = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (length != null && length > 0) return length;
    if (encoded != null) return utf8Length(encoded);
    final data = response.data;
    if (data == null) return 0;
    if (data is List<int>) return data.length;
    return utf8Length(data is String ? data : jsonEncode(data));
  }

  /// `utf8.encode(s).length` without materialising the encoding.
  ///
  /// The metering fallback runs on almost every JSON miss (the platform strips
  /// `Content-Length` when it gunzips), and `utf8.encode` allocated and filled
  /// a full byte copy of the body — 130 KB for a station catalogue — on the UI
  /// isolate only to read its `.length`. Counting is the same number:
  /// 1 byte below U+0080, 2 below U+0800, 4 for a surrogate *pair*, and 3 for
  /// everything else — including a lone surrogate, which `Utf8Encoder`
  /// replaces with U+FFFD (three bytes). Pinned by a test against the encoder.
  @visibleForTesting
  static int utf8Length(String s) {
    var bytes = 0;
    final length = s.length;
    for (var i = 0; i < length; i++) {
      final unit = s.codeUnitAt(i);
      if (unit < 0x80) {
        bytes += 1;
      } else if (unit < 0x800) {
        bytes += 2;
      } else if ((unit & 0xFC00) == 0xD800 &&
          i + 1 < length &&
          (s.codeUnitAt(i + 1) & 0xFC00) == 0xDC00) {
        bytes += 4;
        i++;
      } else {
        bytes += 3;
      }
    }
    return bytes;
  }

  static Uint8List _asBytes(Object? data) {
    if (data is Uint8List) return data;
    if (data is List<int>) return Uint8List.fromList(data);
    throw StateError('Expected bytes, got ${data.runtimeType}');
  }

  static bool _validateJsonBytes(
    Object? body,
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    try {
      if (body is! List<int>) {
        throw const FormatException('Expected JSON bytes');
      }
      jsonDecode(utf8.decode(body));
      return true;
    } on FormatException catch (error, stackTrace) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.unknown,
          error: error,
          stackTrace: stackTrace,
        ),
      );
      return false;
    }
  }

  static void _rejectUnrestored304(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) => handler.reject(
    DioException(
      requestOptions: response.requestOptions,
      response: response,
      type: DioExceptionType.unknown,
      error: StateError('ETag 304 without a matching cached body'),
    ),
  );

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final store = _store;
    final uri = options.uri;
    if (store == null || !_cacheable(options, uri)) {
      handler.next(options);
      return;
    }
    final url = uri.toString();
    final key = _rowKey(options, uri, url);

    // Immutable tiles: the URL's [tileCacheKey] is the key — serve SQLite hits
    // locally. Never send If-None-Match (content is pinned by the URL;
    // revalidation is pointless).
    //
    // A row the app planted from its own bundle is not a hit: nothing the
    // origin said is behind it. The request goes out and a 200 replaces the
    // row; falling back to it when the network cannot answer is the caller's
    // call (`MapTileCache`), because only the caller knows it wants a fallback.
    if (_isBytes(options) && isImmutableTile(uri)) {
      final cached = await store.readBytes(key, accept: _notSeed);
      if (cached != null) {
        // Hit metering lives in [EtagCacheStore.readBytes].
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: cached.bytes,
            headers: Headers.fromMap({
              'etag': [cached.etag],
              if (cached.contentType != null)
                Headers.contentTypeHeader: [cached.contentType!],
            }),
          ),
        );
        return;
      }
      handler.next(options);
      return;
    }

    final validator =
        options.extra[validateCacheBodyKey] as ByteCacheValidator?;
    if (_isBytes(options) && validator != null) {
      final cached = await store.readBytes(
        key,
        touch: false,
        recordHit: false,
        accept: (_, etag) => isEntityTag(etag) && !_isUrlHashEtag(etag),
      );
      // Pin the validated bytes that supplied the conditional ETag. A
      // concurrent writer can replace the row even with the same ETag.
      options.headers.remove(HttpHeadersEtag.ifNoneMatch);
      if (cached != null && _acceptBytes(validator, cached.bytes)) {
        options.extra[_conditionalBytesKey] = cached;
        options.headers[HttpHeadersEtag.ifNoneMatch] = cached.etag;
      }
      handler.next(options);
      return;
    }

    // An older client may have cached this URL after decoding JSON. Only
    // revalidate if the row can supply the requested representation on 304.
    final etag = await store.readEtag(key, binary: _isBytes(options));
    // Never send a synthetic URL-hash If-None-Match — the origin doesn't know it.
    if (etag != null && !_isUrlHashEtag(etag)) {
      options.headers[HttpHeadersEtag.ifNoneMatch] = etag;
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final validateJson = options.extra[validateJsonBytesKey] == true;
    final validator =
        options.extra[validateCacheBodyKey] as ByteCacheValidator?;
    // Validate before a fresh response can replace a cache row or reach the
    // region client. A 304 has no body until the matching row is restored.
    if (validateJson &&
        response.statusCode != 304 &&
        !_validateJsonBytes(response.data, response, handler)) {
      return;
    }
    final store = _store;
    final uri = options.uri;
    if (store != null && _cacheable(options, uri)) {
      final url = uri.toString();
      final key = _rowKey(options, uri, url);
      final binary = _isBytes(options);
      final post = options.method.toUpperCase() == 'POST';
      if (response.statusCode == 304) {
        final validated = options.headers[HttpHeadersEtag.ifNoneMatch];
        if (binary) {
          final sent = options.extra[_conditionalBytesKey] as CachedBytes?;
          final CachedBytes? cached;
          if (validator == null) {
            cached = await store.readBytes(
              key,
              accept: (_, etag) => etag == validated,
            );
          } else {
            // An unsolicited 304 or a response for another validator cannot
            // establish the body. Retain the existing failover on eviction or
            // replacement by a different validator while the request was out.
            final returnedTags = response.headers['etag'];
            final returnedTag = returnedTags?.singleOrNull;
            cached =
                sent != null &&
                    sent.etag == validated &&
                    (returnedTags == null ||
                        (returnedTag != null &&
                            _weakTag(returnedTag) == _weakTag(sent.etag))) &&
                    await store.readEtag(key, binary: true) == validated
                ? sent
                : null;
          }
          if (cached != null) {
            if (validateJson &&
                validator == null &&
                !_validateJsonBytes(cached.bytes, response, handler)) {
              return;
            }
            response.statusCode = 200;
            response.data = cached.bytes;
            response.headers.set('etag', cached.etag);
            response.extra[revalidatedBytesKey] = true;
            // For pinned bytes the read was speculative, so meter the actual
            // 304 hit here. Other binary hits are metered in readBytes.
            final usage = _usage;
            if (sent != null && usage != null) {
              unawaited(usage.record(down: 0, hit: true, saved: cached.size));
            }
            handler.next(response);
            return;
          }
        } else {
          // readJson, not read + jsonDecode: this is the hottest cache path
          // (the big station catalogues 304 on almost every open), and the
          // parse belongs on the worker hop the store's gunzip already pays —
          // Dio's own isolate offload never sees a 304, it has no body.
          final cached = await store.readJson(
            key,
            accept: (_, etag) => etag == validated,
          );
          if (cached != null) {
            // Present the revalidated cache as a normal 200 to callers above.
            response.statusCode = 200;
            response.data = cached.data;
            response.headers.set('etag', cached.etag);
            final usage = _usage;
            if (usage != null) {
              unawaited(usage.record(down: 0, hit: true, saved: cached.size));
            }
            // The server has just vouched for the copy: a stale-if-error
            // request's offline label counts its age from here. Only those
            // pay the write — nothing else reads it.
            if (StaleIfError.of(options) != null) {
              unawaited(store.markFetched(key, AppTime.utc, etag: cached.etag));
            }
            handler.next(response);
            return;
          }
        }
        // The entry was evicted or replaced between request and response, so
        // there is no confirmed body to serve. Reject a bodyless 304 as
        // retryable so the region client fails over (and on retry the now-empty
        // cache sends no If-None-Match → a full 200) or raises an honest error
        // on the last host.
        _rejectUnrestored304(response, handler);
        return;
      } else if (response.statusCode == 200) {
        // Encode the JSON body once and reuse it for both the byte estimate
        // and the store write. It used to be serialised twice — once inside
        // _downBytes' no-Content-Length fallback (the *normal* case here: the
        // platform strips Content-Length when it transparently gunzips) and
        // again for the store — which was two full passes over a 100 KB
        // object graph on the UI isolate, per cache miss, at first page load.
        final String? jsonBody = binary || response.data == null
            ? null
            : response.data is String
            ? response.data as String
            : jsonEncode(response.data);
        final down = jsonBody != null
            ? _downBytes(response, encoded: jsonBody)
            : _downBytes(response);
        final immutable =
            post || (binary && response.data != null && isImmutableTile(uri));
        var etag = response.headers['etag']?.singleOrNull;
        if (immutable) {
          // POST (a dashboard query whose body is a constant) and URL-pinned
          // tiles both carry their content in the URL — ignore any server ETag
          // and always store under the URL hash.
          etag = etagFromUrl(uri);
          response.headers.set('etag', etag);
        }
        // Non-immutable: ETag only — no ETag ⇒ no store. Immutable responses
        // always set the synthetic URL-hash ETag above, so this guard doubles
        // as "immutable or server-etagged".
        if (etag != null && response.data != null) {
          if (binary) {
            final bytes = _asBytes(response.data);
            if (validator == null ||
                (isEntityTag(etag) && _acceptBytes(validator, bytes))) {
              unawaited(
                store.writeBytes(
                  key,
                  etag: etag,
                  bytes: bytes,
                  contentType: response.headers.value(
                    Headers.contentTypeHeader,
                  ),
                  size: down,
                ),
              );
            }
          } else {
            unawaited(
              store.write(
                key,
                etag: etag,
                body: jsonBody!,
                contentType: response.headers.value(Headers.contentTypeHeader),
                size: down,
                fetchedAt: AppTime.utc,
              ),
            );
          }
        }
        final usage = _usage;
        if (usage != null) {
          unawaited(usage.record(down: down, hit: false, saved: 0));
        }
      }
    } else if (validateJson && response.statusCode == 304) {
      _rejectUnrestored304(response, handler);
      return;
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final store = _store;
    if (store == null) {
      handler.next(err);
      return;
    }
    final options = err.requestOptions;
    final uri = options.uri;
    final status = err.response?.statusCode;
    // Basemap PBF only — ocean / uncovered z/x/y is stable. Not radar/sat/DPM.
    if (_cacheable(options, uri) &&
        _isBytes(options) &&
        status == 404 &&
        isBasemapPbf(uri)) {
      await store.writeBytes(
        _rowKey(options, uri, uri.toString()),
        etag: negativeTileEtag,
        bytes: Uint8List(0),
        contentType: 'application/octet-stream',
        size: 0,
      );
      final usage = _usage;
      if (usage != null) {
        unawaited(usage.record(down: 0, hit: false, saved: 0));
      }
    }

    // Offline fallback for status-dashboard POSTs: the query body is a
    // constant, so the URL pins the content and a previously stored 200 is a
    // perfectly good answer when the network refuses another one. This is the
    // only place a POST is served from cache — online, the request always goes
    // out and the fresh 200 replaces the entry.
    if (!_isBytes(options) &&
        options.method.toUpperCase() == 'POST' &&
        status == null &&
        uri.host == 'status.exptech.dev') {
      final cached = await store.readJson(
        _rowKey(options, uri, uri.toString()),
      );
      if (cached != null) {
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: cached.data,
            headers: Headers.fromMap({
              'etag': [cached.etag],
            }),
          ),
        );
        return;
      }
    }

    // Stale-if-error, for a GET that asked for it: offer the saved body, but
    // let the failure through — the region client may yet reach another
    // host, and only the caller knows when every host has failed (see
    // [StaleIfError]).
    final staleIfError = StaleIfError.of(options);
    if (staleIfError != null &&
        !_isBytes(options) &&
        options.method.toUpperCase() == 'GET' &&
        _cacheable(options, uri) &&
        StaleIfError.covers(err)) {
      final cached = await store.readJson(
        _rowKey(options, uri, uri.toString()),
      );
      if (cached != null) {
        staleIfError.offer((data: cached.data, fetchedAt: cached.fetchedAt));
      }
    }
    handler.next(err);
  }
}

/// Header-name constants used by [EtagInterceptor].
abstract final class HttpHeadersEtag {
  static const String ifNoneMatch = 'if-none-match';
}
