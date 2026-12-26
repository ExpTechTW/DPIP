import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/cache/etag_cache_policy.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/cache/response_size.dart';
import 'package:dpip/core/network/cache/stale_if_error.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/realtime/app_time.dart';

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
/// no `If-None-Match`. They are stored under `tileCacheKey`, so the same tile
/// fetched from either region host is one row.
/// A `200` is always stored under a synthetic [EtagCachePolicy.etagFromUrl]
/// (server ETag is ignored — the URL already pins the content). Basemap `404`
/// is negatively cached (empty + [negativeTileEtag]); radar/sat/DPM 404s are
/// not. A row the app planted from its bundled basemap
/// ([EtagCacheStore.isSeedEtag]) is not a local hit: the request goes out and a
/// `200` (or a basemap `404`) replaces the row.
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

  static bool _acceptBytes(ByteCacheValidator validate, Uint8List bytes) {
    try {
      validate(bytes);
      return true;
    } on FormatException {
      return false;
    }
  }

  static bool _notSeed(String _, String etag) =>
      !EtagCacheStore.isSeedEtag(etag);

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

  /// The entry was evicted or replaced between request and response, so there
  /// is no confirmed body to serve. Reject a bodyless 304 as retryable so the
  /// region client fails over (and on retry the now-empty cache sends no
  /// If-None-Match → a full 200) or raises an honest error on the last host.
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
    if (store == null || !EtagCachePolicy.isCacheable(options, uri)) {
      handler.next(options);
      return;
    }
    final url = uri.toString();
    final key = EtagCachePolicy.rowKey(options, uri, url);

    // Immutable tiles: the URL's `tileCacheKey` is the key — serve SQLite hits
    // locally. Never send If-None-Match (content is pinned by the URL;
    // revalidation is pointless).
    //
    // A row the app planted from its own bundle is not a hit: nothing the
    // origin said is behind it. The request goes out and a 200 replaces the
    // row; falling back to it when the network cannot answer is the caller's
    // call (`MapTileCache`), because only the caller knows it wants a fallback.
    if (EtagCachePolicy.isBytes(options) &&
        EtagCachePolicy.isImmutableTile(uri)) {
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
    if (EtagCachePolicy.isBytes(options) && validator != null) {
      final cached = await store.readBytes(
        key,
        touch: false,
        recordHit: false,
        accept: (_, etag) =>
            EtagCachePolicy.isEntityTag(etag) &&
            !EtagCachePolicy.isUrlHashEtag(etag),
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
    final etag = await store.readEtag(
      key,
      binary: EtagCachePolicy.isBytes(options),
    );
    // Never send a synthetic URL-hash If-None-Match — the origin doesn't know it.
    if (etag != null && !EtagCachePolicy.isUrlHashEtag(etag)) {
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
    // Validate before a fresh response can replace a cache row or reach the
    // region client. A 304 has no body until the matching row is restored.
    if (validateJson &&
        response.statusCode != 304 &&
        !_validateJsonBytes(response.data, response, handler)) {
      return;
    }
    final store = _store;
    final uri = options.uri;
    if (store != null && EtagCachePolicy.isCacheable(options, uri)) {
      final key = EtagCachePolicy.rowKey(options, uri, uri.toString());
      if (response.statusCode == 304) {
        await (EtagCachePolicy.isBytes(options)
            ? _restoreBytes(store, key, response, handler)
            : _restoreJson(store, key, response, handler));
        return;
      } else if (response.statusCode == 200) {
        _storeFresh(store, key, uri, response);
      }
    } else if (validateJson && response.statusCode == 304) {
      _rejectUnrestored304(response, handler);
      return;
    }
    handler.next(response);
  }

  /// Answers a binary `304` with the bytes it confirmed.
  Future<void> _restoreBytes(
    EtagCacheStore store,
    String key,
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final validator =
        options.extra[validateCacheBodyKey] as ByteCacheValidator?;
    final validated = options.headers[HttpHeadersEtag.ifNoneMatch];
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
                      EtagCachePolicy.weakTag(returnedTag) ==
                          EtagCachePolicy.weakTag(sent.etag))) &&
              await store.readEtag(key, binary: true) == validated
          ? sent
          : null;
    }
    if (cached == null) {
      _rejectUnrestored304(response, handler);
      return;
    }
    if (options.extra[validateJsonBytesKey] == true &&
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
  }

  /// Answers a JSON `304` with the body it confirmed, as a normal `200` to
  /// callers above.
  Future<void> _restoreJson(
    EtagCacheStore store,
    String key,
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final validated = options.headers[HttpHeadersEtag.ifNoneMatch];
    // readJson, not read + jsonDecode: this is the hottest cache path
    // (the big station catalogues 304 on almost every open), and the
    // parse belongs on the worker hop the store's gunzip already pays —
    // Dio's own isolate offload never sees a 304, it has no body.
    final cached = await store.readJson(
      key,
      accept: (_, etag) => etag == validated,
    );
    if (cached == null) {
      _rejectUnrestored304(response, handler);
      return;
    }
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
  }

  /// Writes a `200` to the store when it has a validator — or a URL that pins
  /// its content — and meters what it cost.
  void _storeFresh(
    EtagCacheStore store,
    String key,
    Uri uri,
    Response<dynamic> response,
  ) {
    final options = response.requestOptions;
    final validator =
        options.extra[validateCacheBodyKey] as ByteCacheValidator?;
    final binary = EtagCachePolicy.isBytes(options);
    final post = options.method.toUpperCase() == 'POST';
    // Encode the JSON body once and reuse it for both the byte estimate
    // and the store write. It used to be serialised twice — once inside
    // downloadedBytes' no-Content-Length fallback (the *normal* case here: the
    // platform strips Content-Length when it transparently gunzips) and
    // again for the store — which was two full passes over a 100 KB
    // object graph on the UI isolate, per cache miss, at first page load.
    final String? jsonBody = binary || response.data == null
        ? null
        : response.data is String
        ? response.data as String
        : jsonEncode(response.data);
    final down = jsonBody != null
        ? downloadedBytes(response, encoded: jsonBody)
        : downloadedBytes(response);
    final immutable =
        post ||
        (binary &&
            response.data != null &&
            EtagCachePolicy.isImmutableTile(uri));
    var etag = response.headers['etag']?.singleOrNull;
    if (immutable) {
      // POST (a dashboard query whose body is a constant) and URL-pinned
      // tiles both carry their content in the URL — ignore any server ETag
      // and always store under the URL hash.
      etag = EtagCachePolicy.etagFromUrl(uri);
      response.headers.set('etag', etag);
    }
    // Non-immutable: ETag only — no ETag ⇒ no store. Immutable responses
    // always set the synthetic URL-hash ETag above, so this guard doubles
    // as "immutable or server-etagged".
    if (etag != null && response.data != null) {
      if (binary) {
        final bytes = _asBytes(response.data);
        if (validator == null ||
            (EtagCachePolicy.isEntityTag(etag) &&
                _acceptBytes(validator, bytes))) {
          unawaited(
            store.writeBytes(
              key,
              etag: etag,
              bytes: bytes,
              contentType: response.headers.value(Headers.contentTypeHeader),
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
    if (EtagCachePolicy.isCacheable(options, uri) &&
        EtagCachePolicy.isBytes(options) &&
        status == 404 &&
        EtagCachePolicy.isBasemapPbf(uri)) {
      await store.writeBytes(
        EtagCachePolicy.rowKey(options, uri, uri.toString()),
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
    if (!EtagCachePolicy.isBytes(options) &&
        options.method.toUpperCase() == 'POST' &&
        status == null &&
        uri.host == 'status.exptech.dev') {
      final cached = await store.readJson(
        EtagCachePolicy.rowKey(options, uri, uri.toString()),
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
        !EtagCachePolicy.isBytes(options) &&
        options.method.toUpperCase() == 'GET' &&
        EtagCachePolicy.isCacheable(options, uri) &&
        StaleIfError.covers(err)) {
      final cached = await store.readJson(
        EtagCachePolicy.rowKey(options, uri, uri.toString()),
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
