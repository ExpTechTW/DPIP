/// Dart's side of the MapLibre tile cache — the authority for tile bytes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/etag_cache_store.dart';
import 'package:dpip/core/network/etag_interceptor.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/network/tile_hosts.dart';
import 'package:dpip/shared/map/radar_palette.dart';
import 'package:dpip/shared/map/tile_url.dart';
import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:maplibre_gl/maplibre_gl.dart';

/// What one L1 warm actually accomplished.
///
/// [resident] is probed after injection rather than inferred from the request:
/// the SQLite store may miss, another consumer may have displaced an entry, or
/// native may have trimmed at its byte cap.
typedef TileWarmResult = ({int injected, Set<String> resident});

/// Downloads one tile: its body (empty when the origin says there is nothing
/// there), or a throw when the network did not answer.
typedef TileFetch = Future<Uint8List> Function(String url);

/// Owns tile bytes for MapLibre: SQLite persistence, traffic metering, and the
/// warm path that pushes bytes into native memory before they are needed.
///
/// ## Why the app caches tiles at all
/// MapLibre keeps its own ambient database, but it only fills on a *live*
/// download. The app already has these bytes in [EtagCacheStore] (shared with
/// every other HTTP fetch, metered, and swept on the app's own policy), so the
/// native side is bound to ask here first.
///
/// ## Why this is fast now
/// The bridge is **batched in both directions and blocking in neither**. Native
/// coalesces the tiles a viewport asks for into one [getBatch], answered by one
/// `IN` query; downloaded bodies come back as one [putBatch], written in one
/// transaction. The previous design asked per tile and parked the requesting
/// thread on a 100 ms timeout — under a timeline scrub that timeout fired
/// constantly, and every timeout read as a cache *miss*, so the app
/// re-downloaded tiles it already had on disk.
///
/// ## The warm path
/// [warm] is the reason a scrub can be smooth: the caller names the tile URLs a
/// frame is about to need, and this reads them out of SQLite and injects them
/// into native's in-process mirror. When the frame is then revealed, MapLibre
/// resolves every tile from memory — no IPC, no SQLite, no network.
///
/// ## Planted rows
/// Rows the app planted from its bundled basemap (`BasemapSeeder`,
/// [EtagCacheStore.isSeedEtag]) are a fallback, never an answer. Native
/// replays whatever this class hands it as an immutable 200, so serving one as
/// a hit would pin it for the session and keep it in the store for good. A
/// demand for one therefore goes to the network first ([fetch]), inside the
/// same `getBatch`, and the planted body is handed over only when the network
/// cannot supply the tile in time. The download replaces the row, so each
/// planted tile is asked about at most until the first time the network
/// answers. The warm path never injects one at all.
///
/// ## Region failover
/// A tile on a region host ([tileRoute]) names one region, and MapLibre
/// downloads it from that region alone: when that host is down the frame list
/// fails over and the tiles do not, and a radar frame with no tiles reads as
/// "no rain". MapLibre reports nothing about a download that failed, so this
/// side takes over a miss on such a host in two cases — native has asked for it
/// before and never delivered it (its download failed — a cancel this side
/// issued does not count, see [_unanswered]), or the host failed the last tile
/// request this side made. Those misses go through the cache's `fetch`
/// ([fetchThrough] in the app), which fails over like any `ApiClient` request,
/// inside the same `getBatch` budget as a planted tile; one that lands late is
/// stored and pushed into L1 the same way.
///
/// ## One row per tile, not per host
/// Every store read and write goes through [tileCacheKey]. Native and the
/// warm path keep the URL MapLibre requests; the store keeps one row for the
/// tile whichever region host the URL names, so a region switch or a failover
/// finds the copy already on disk.
class MapTileCache {
  /// Temporary, code-owned switch for the tile timing trace.
  ///
  /// Keep this off in normal development: cache tracing deliberately adds
  /// probes and log writes to the hottest map path. Turn it on only while
  /// reproducing a raster flicker, then search the app log for `TILE TRACE`.
  /// [kDebugMode] below is a second hard gate, so changing this cannot make a
  /// release build persist tile URLs or pay the diagnostic overhead.
  static bool traceEnabled = false;

  static int _traceSequence = 0;

  /// Emits one line in a stable format shared by cache, warmer and timeline.
  ///
  /// The message is a callback, not a string. These calls sit on the demand and
  /// warm paths — several per crossed frame, one per injection chunk — and an
  /// eager argument is built before the call can decline it: a release build
  /// interpolated every line, summed the bytes of every tile in the chunk to do
  /// it, and then threw the result away. [kDebugMode] is a compile-time
  /// constant, so with a callback the whole thing folds out of a release build.
  static void trace(String Function() message) {
    if (!kDebugMode || !traceEnabled) return;
    Log.debug('TILE TRACE ${message()}');
  }

  /// [usage] meters tiles native downloaded. Cache *hits* are metered inside
  /// [EtagCacheStore], so they must never be counted again here.
  //
  // Not an initializing formal: Dart has no private *named* parameter, and the
  // field must stay private.
  ///
  /// [fetch] is how a demand for a planted tile asks the network first, and
  /// how a tile whose region host is failing is fetched from the other region
  /// (see "Region failover" above); with none, planted rows are served only as
  /// a fallback to native's own download failing, which this class never sees
  /// — so in practice not at all — and nothing fails over. Bootstrap passes
  /// [fetchThrough].
  ///
  /// [hostFailing] says whether a tile's region host failed the last request
  /// [fetch] made to it; bootstrap passes `ApiClient.tileHostFailing`.
  MapTileCache(
    this._store, {
    NetworkUsageStore? usage,
    TileFetch? fetch,
    bool Function(String url)? hostFailing,
    Duration plantedNetworkBudget = defaultPlantedNetworkBudget,
    // ignore: prefer_initializing_formals
  }) : _usage = usage,
       // ignore: prefer_initializing_formals
       _fetch = fetch,
       // ignore: prefer_initializing_formals
       _hostFailing = hostFailing,
       // ignore: prefer_initializing_formals
       _plantedNetworkBudget = plantedNetworkBudget;

  final EtagCacheStore _store;
  // Not initializing formals: Dart has no private *named* parameter, and these
  // fields must stay private.
  // ignore: prefer_initializing_formals
  final NetworkUsageStore? _usage;
  final TileFetch? _fetch;
  final bool Function(String url)? _hostFailing;

  /// A [TileFetch] through the app's own HTTP stack, so the download is
  /// metered and stored like any other — the interceptor replaces the planted
  /// row with it — and a tile every region carries fails over to the other
  /// region ([ApiClient.getTileBytes]).
  static TileFetch fetchThrough(ApiClient client) => (url) async {
    try {
      return (await client.getTileBytes(url)).bytes;
    } on DioException catch (error) {
      // The origin saying "nothing here" is an answer, and the interceptor has
      // already stored it in place of the planted row.
      if (error.response?.statusCode == 404) return Uint8List(0);
      rethrow;
    }
  };

  /// How long a demand may spend asking the network — about planted tiles, or
  /// about tiles failing over — before it answers native with what it has.
  ///
  /// Under native's own wait for a `getBatch` answer (2.5 s on Android, 4 s
  /// on iOS) — past it native gives up on this side and downloads the tile
  /// itself, and an offline map would get nothing at all.
  static const Duration defaultPlantedNetworkBudget = Duration(
    milliseconds: 1800,
  );
  final Duration _plantedNetworkBudget;

  /// Downloads in flight for one demand. A viewport of planted tiles is at
  /// most a few dozen, and this is what the radio carries at once.
  static const int _plantedFetchConcurrency = 6;

  /// After a demand in which the network answered nothing, later demands hand
  /// over planted bodies at once for this long instead of waiting out
  /// [defaultPlantedNetworkBudget] again for each new viewport.
  static const Duration _networkDownHold = Duration(seconds: 10);

  /// Running since the network last failed every planted fetch of a demand;
  /// null while it is believed to answer.
  Stopwatch? _networkDownFor;

  /// Planted bodies handed to native this session. Native keeps them in L1,
  /// where a repeat request would get the planted body again without asking
  /// this side, so they are dropped once the network is seen to answer.
  final Set<String> _plantedInL1 = {};

  /// Region-host tiles this side answered with a miss and native has not
  /// delivered since, oldest first. Native asks again only when its own
  /// download did not land, which is the one sign of a failed download this
  /// side ever gets (see "Region failover").
  ///
  /// A download that did not land because it was cancelled is not a failure.
  /// The cancels this side issues ([cancelFetches]) are forgotten here as
  /// they are sent. MapLibre's own — a tile that leaves the viewport
  /// mid-download — never reach Dart: the fork's tile bridge
  /// (`MapLibreDartTileBridge`, Java and Swift) calls only `cacheablePatterns`,
  /// `getBatch` and `putBatch`, and says nothing when a request is dropped. A
  /// tile like that, asked for again, is taken over once, from the selected
  /// region first (`ApiClient.getTileBytes`) — one download in place of
  /// native's.
  final Set<String> _unanswered = {};

  /// Ceiling on [_unanswered]. A delivered tile leaves it within one
  /// `putBatch`, so what stays is what failed or was cancelled; the oldest of
  /// those are the least likely to be asked for again.
  static const int _unansweredCap = 1024;

  /// What a demand waits for before reading the store — see [servesAfter].
  Future<void>? _ready;

  /// Ceiling on that wait. Native's own budget for the answer is 2.5 s.
  static const Duration _readyWait = Duration(milliseconds: 500);

  /// Native's in-process mirror budget.
  ///
  /// This tier is a staging buffer for the warm path, not a second copy of the
  /// store: the store stays the source of truth for every byte, and anything
  /// the mirror does not hold is read back from it. Sizing it is a trade-off —
  /// too small and a warm band ([RasterTimelineLayer.warmRadius]) evicts its
  /// own earlier tiles mid-injection and re-reads them on every settle; too
  /// large and the mirror quietly becomes the real cache, leaving
  /// [EtagCacheStore] doing nothing but the cold start.
  ///
  /// 48 MB holds hundreds of frame viewports plus the basemap. [warm]'s fill
  /// mode tops it up outward from the current frame until it is near this cap,
  /// then stops — the mirror trims LRU beyond it, dropping the frames a scrub
  /// swept past.
  static const int defaultMemoryBytes = 48 * 1024 * 1024;

  /// Tiles per `injectTiles` message — roughly one frame's viewport.
  static const int _injectChunk = 24;

  /// L2 URLs read at once while filling L1 — 16 typical frame viewports.
  ///
  /// The candidate window is deliberately much wider than memory. Reading its
  /// every body before injection briefly doubled tens of MiB in Dart, even
  /// though fill mode stopped once native reached its cap. This stays aligned
  /// to both [_injectChunk] and SQLite's 400-variable query chunk.
  static const int _fillReadChunk = _injectChunk * 16;

  /// URLs per native L1-presence probe.
  ///
  /// A settled radar fill can name 12k+ tiles. Sending that as one platform
  /// message makes iOS decode a huge string array and perform every lookup on
  /// the platform thread before it can draw again. Bounded probes preserve the
  /// same answer while giving the event loop regular scheduling points.
  static const int _probeChunk = _fillReadChunk;

  /// Large fills are intentionally exhaustive, but not urgent. Briefly yield
  /// after this many native messages so pointer/lifecycle/render work can run
  /// while L1 is filled in the background.
  static const int _messagesPerSlice = 4;
  static const Duration _cooperativePause = Duration(milliseconds: 2);

  /// The cap [install] sized the mirror with — remembered so a fill warm can
  /// estimate how much it may inject without overshooting into a trim.
  int _memoryLimit = defaultMemoryBytes;

  /// Binds this store as the tile authority and sizes the native mirror.
  ///
  /// The patterns come from [EtagInterceptor.immutableAssetMarkers] — the same
  /// list [_isTile] gates on — so native can never end up asking about a URL
  /// this store would refuse to keep.
  Future<void> install({int memoryBytes = defaultMemoryBytes}) async {
    _memoryLimit = memoryBytes;
    await bindMapLibreTileCache(
      cacheablePatterns: EtagInterceptor.immutableAssetMarkers,
      getBatch: _onGetBatch,
      putBatch: _onPutBatch,
    );
    await setMapLibreTileMemoryLimit(memoryBytes);
    trace(() => 'config install limit=${_bytes(memoryBytes)}');
  }

  /// Re-applies settings that can be sent before MapLibre's channel exists.
  ///
  /// Bootstrap binds the Dart handlers before the first platform map is
  /// created. Native pulls the URL patterns when it attaches, but the memory
  /// cap is a Dart-to-native setting and that early message can be lost. The
  /// scaffold calls this once it owns a live controller so L1 is really the
  /// configured 48 MB instead of native's 2 MB bootstrap default.
  Future<void> syncNativeConfiguration() async {
    await setMapLibreTileMemoryLimit(_memoryLimit);
    trace(() => 'config live-sync limit=${_bytes(_memoryLimit)}');
  }

  /// Holds every demand until [ready] completes (for at most half a second).
  ///
  /// Bootstrap passes the basemap seeding here: the home backdrop asks for
  /// tiles within a second of launch, and on a fresh install with no network
  /// a demand that beat the seeding to the store would find it empty.
  void servesAfter(Future<void> ready) {
    final pending = ready.catchError((Object _) {});
    _ready = pending;
    unawaited(
      pending.whenComplete(() {
        if (identical(_ready, pending)) _ready = null;
      }),
    );
  }

  /// Native asked for tile bodies — answer the ones we hold; a store miss
  /// keeps the native-download path.
  Future<List<MapLibreTile>> _onGetBatch(List<String> urls) async {
    final elapsed = Stopwatch()..start();
    final wanted = urls.where(_isTile).toList(growable: false);
    if (wanted.isEmpty) return const [];
    final ready = _ready;
    if (ready != null) {
      await ready.timeout(_readyWait, onTimeout: () {});
    }
    // Hit metering lives inside [EtagCacheStore.readBytesBatch] — never
    // double-count these serves here.
    final hits = await _readTiles(wanted, accept: _notPlanted);
    final forged = await _tilesFromCache([
      for (final entry in hits.entries) (entry.key, entry.value),
    ]);
    final served = <String, MapLibreTile>{
      for (final tile in forged) tile.url: tile,
    };
    final planted = await _servePlanted([
      for (final url in wanted)
        if (!served.containsKey(url) && _mayBePlanted(url)) url,
    ], elapsed: elapsed);
    served.addAll(planted);
    final failedOver = await _failOver([
      for (final url in wanted)
        if (!served.containsKey(url)) url,
    ], elapsed: elapsed);
    served.addAll(failedOver);
    // Under a non-standard radar palette a miss must not go to native's own
    // download: that body would be the server's palette and would paint
    // first, before the next cache hit could correct it. Fetch and recolour
    // it here instead, inside the same demand budget; anything that does
    // not arrive in time still falls back to native.
    final paletteFetched = await _fetchPaletteTiles([
      if (RadarPaletteTransform.active)
        for (final url in wanted)
          if (!served.containsKey(url) && _isRadarTile(url)) url,
    ], elapsed: elapsed);
    served.addAll(paletteFetched);
    trace(
      () =>
          'demand l1-miss=${wanted.length} '
          'l2-hit=${hits.length} l2-miss=${wanted.length - served.length} '
          '${planted.isEmpty ? '' : 'planted=${planted.length} '}'
          '${failedOver.isEmpty ? '' : 'failover=${failedOver.length} '}'
          '${paletteFetched.isEmpty ? '' : 'palette=${paletteFetched.length} '}'
          'bytes=${_bytes(_tileBytes(served.values))} '
          'dt=${elapsed.elapsedMilliseconds}ms '
          'sample=${_urls(wanted)}',
    );
    return served.values.toList();
  }

  /// Fetches radar misses this side when the active palette forbids handing
  /// native the server's own colours. Exposed for the same demand budget as
  /// planted tiles; an empty or disabled fetch leaves the misses to native.
  Future<Map<String, MapLibreTile>> _fetchPaletteTiles(
    List<String> urls, {
    required Stopwatch elapsed,
  }) async {
    final fetch = _fetch;
    if (fetch == null || urls.isEmpty || _networkBelievedDown) {
      return const {};
    }
    final budget = _plantedNetworkBudget - elapsed.elapsed;
    if (budget <= Duration.zero) return const {};
    final fresh = await _fetchFresh(fetch, urls, budget);
    trace(() => 'palette network=${fresh.length}/${urls.length}');
    return fresh;
  }

  /// Answers [candidates] that have a planted row: from the network when it
  /// answers within [defaultPlantedNetworkBudget], from the planted body when it does
  /// not. A candidate with no row at all is left to native's own download.
  Future<Map<String, MapLibreTile>> _servePlanted(
    List<String> candidates, {
    required Stopwatch elapsed,
  }) async {
    if (candidates.isEmpty) return const {};
    final keys = [for (final url in candidates) tileCacheKey(url)];
    final etags = await _store.etagsFor(keys);
    final planted = [
      for (var i = 0; i < candidates.length; i++)
        if (etags[keys[i]] case final etag?
            when EtagCacheStore.isSeedEtag(etag))
          candidates[i],
    ];
    if (planted.isEmpty) return const {};

    final served = <String, MapLibreTile>{};
    final fetch = _fetch;
    final budget = _plantedNetworkBudget - elapsed.elapsed;
    if (fetch != null && !_networkBelievedDown && budget > Duration.zero) {
      served.addAll(await _fetchFresh(fetch, planted, budget));
    }
    final fallback = [
      for (final url in planted)
        if (!served.containsKey(url)) url,
    ];
    if (fallback.isEmpty) return served;
    // Re-checked by the read itself: a download that replaced the row while
    // the network was being asked is a real hit and is left to the next
    // demand rather than served as planted.
    final bodies = await _readTiles(fallback, accept: _isPlanted);
    for (final entry in bodies.entries) {
      served[entry.key] = await _tileFromCache(entry.key, entry.value);
      _plantedInL1.add(entry.key);
    }
    trace(
      () =>
          'planted fallback=${bodies.length}/${fallback.length} '
          'network-down=$_networkBelievedDown',
    );
    return served;
  }

  /// Downloads [urls] for at most [budget], returning what arrived in time.
  ///
  /// A download still running at the deadline is not cancelled: when it lands
  /// the interceptor has stored it, and it is pushed into L1 over the planted
  /// body native was handed meanwhile. Nothing new starts after the deadline.
  Future<Map<String, MapLibreTile>> _fetchFresh(
    TileFetch fetch,
    List<String> urls,
    Duration budget,
  ) async {
    final fresh = <String, MapLibreTile>{};
    final late = <MapLibreTile>[];
    var next = 0;
    var answered = 0;
    var expired = false;

    Future<void> worker() async {
      while (!expired && next < urls.length) {
        final url = urls[next++];
        final Uint8List body;
        try {
          body = await fetch(url);
        } catch (_) {
          continue;
        }
        answered++;
        final uri = Uri.parse(url);
        // The origin's 404 arrives as an empty body. Only the basemap's is a
        // tile (open sea, see [_onPutBatch]); anything else is left to native,
        // which reports it to MapLibre as the 404 it is.
        if (body.isEmpty && !EtagInterceptor.isBasemapPbf(uri)) continue;
        // Repaired like a store read: a radar placeholder must not reach
        // ImageIO in the form it rejects.
        var payload = _safeRasterPayload(body, null);
        if (RadarPaletteTransform.active &&
            _isRadarTile(url) &&
            payload.bytes.isNotEmpty) {
          final forged = await RadarPaletteTransform.recolor(payload.bytes);
          if (forged != null) {
            payload = (bytes: forged, contentType: 'image/png');
          }
        }
        final tile = MapLibreTile(
          url: url,
          data: payload.bytes,
          contentType: payload.contentType ?? 'application/octet-stream',
          etag: EtagInterceptor.etagFromUrl(uri),
        );
        if (expired) {
          late.add(tile);
        } else {
          fresh[url] = tile;
        }
      }
    }

    final workers = Future.wait([
      for (var i = 0; i < math.min(_plantedFetchConcurrency, urls.length); i++)
        worker(),
    ]);
    final deadline = Completer<void>();
    final timer = Timer(budget, () {
      if (!deadline.isCompleted) deadline.complete();
    });
    unawaited(
      workers.whenComplete(() {
        if (!deadline.isCompleted) deadline.complete();
      }),
    );
    await deadline.future;
    timer.cancel();
    expired = true;

    if (answered > 0) {
      _networkAnswered();
    } else {
      _networkDownFor = Stopwatch()..start();
    }
    unawaited(
      workers.then((_) async {
        if (late.isEmpty) return;
        _networkAnswered();
        await _injectNetworkRepairs(late);
      }),
    );
    trace(
      () =>
          'planted network=${fresh.length}/${urls.length} '
          'budget=${budget.inMilliseconds}ms',
    );
    return fresh;
  }

  bool get _networkBelievedDown {
    final since = _networkDownFor;
    if (since == null) return false;
    if (since.elapsed < _networkDownHold) return true;
    _networkDownFor = null;
    return false;
  }

  /// Fetches, with region failover, the [misses] native's own download is not
  /// trusted with — see "Region failover" in the class doc. Whatever is not
  /// answered in the budget is left to native and remembered, so the next ask
  /// for it comes back here.
  Future<Map<String, MapLibreTile>> _failOver(
    List<String> misses, {
    required Stopwatch elapsed,
  }) async {
    final fetch = _fetch;
    if (fetch == null || misses.isEmpty) return const {};
    final due = <String>[];
    for (final url in misses) {
      // A tile only one region carries has nowhere to go: native's download
      // is the only one there is.
      if (tileRoute(url) == null) continue;
      if (_unanswered.contains(url) || (_hostFailing?.call(url) ?? false)) {
        due.add(url);
      } else {
        _rememberUnanswered(url);
      }
    }
    if (due.isEmpty) return const {};
    final budget = _plantedNetworkBudget - elapsed.elapsed;
    final fresh = _networkBelievedDown || budget <= Duration.zero
        ? const <String, MapLibreTile>{}
        : await _fetchFresh(fetch, due, budget);
    for (final url in due) {
      if (fresh.containsKey(url)) {
        _unanswered.remove(url);
      } else {
        _rememberUnanswered(url);
      }
    }
    trace(() => 'failover network=${fresh.length}/${due.length}');
    return fresh;
  }

  void _rememberUnanswered(String url) {
    // Re-added, so the set stays ordered by the latest ask.
    _unanswered
      ..remove(url)
      ..add(url);
    if (_unanswered.length > _unansweredCap) {
      _unanswered.remove(_unanswered.first);
    }
  }

  /// The network answered: stop holding planted fallbacks, and drop the ones
  /// native was handed from L1 so its next request for them reaches this side
  /// — and the network — instead of replaying the planted body.
  ///
  /// One needle for the whole basemap, not one per URL: native scans every
  /// resident entry against every needle under a lock. Real basemap entries
  /// dropped with it come straight back from SQLite.
  void _networkAnswered() {
    _networkDownFor = null;
    if (_plantedInL1.isEmpty) return;
    _plantedInL1.clear();
    trace(() => 'planted evict-l1');
    unawaited(
      evict(const [ApiPaths.mapTilesV1])
          .catchError((Object error, StackTrace stackTrace) {
            Log.handle(error, stackTrace, 'MapTileCache planted evict');
          }),
    );
  }

  /// Only the basemap is ever planted; everything else skips the probe.
  static bool _mayBePlanted(String url) => url.contains(ApiPaths.mapTilesV1);

  static bool _notPlanted(String _, String etag) =>
      !EtagCacheStore.isSeedEtag(etag);

  static bool _isPlanted(String _, String etag) =>
      EtagCacheStore.isSeedEtag(etag);

  /// Native downloaded tiles — persist and meter them.
  Future<void> _onPutBatch(List<MapLibreTile> tiles) async {
    final writes = <BinaryWrite>[];
    final repaired = <MapLibreTile>[];
    var downloaded = 0;
    for (final tile in tiles) {
      // Native delivered it, so a later ask for it is not a failed download.
      _unanswered.remove(tile.url);
      final uri = Uri.tryParse(tile.url);
      if (uri == null || !EtagInterceptor.isImmutableTile(uri)) continue;
      // A 404 arrives as an empty body. For the basemap that is a deliberate
      // hole worth keeping (ocean / uncovered z-x-y is stable). For anything
      // else — a glyph range that momentarily failed, say — persisting
      // emptiness would serve a blank asset for the next seven days.
      if (tile.data.isEmpty && !EtagInterceptor.isBasemapPbf(uri)) continue;
      final sourceSize = tile.sourceSize ?? tile.data.length;
      downloaded += sourceSize;
      final payload = _safeRasterPayload(tile.data, tile.contentType);
      if (!identical(payload.bytes, tile.data)) {
        repaired.add(
          MapLibreTile(
            url: tile.url,
            data: payload.bytes,
            contentType: payload.contentType,
            etag: tile.etag,
            sourceSize: tile.sourceSize,
          ),
        );
      }
      writes.add((
        url: tileCacheKey(tile.url),
        // The URL is content-addressed, so the synthetic tag is the right key —
        // a new frame is a new URL, never a revalidation of this one.
        etag: EtagInterceptor.etagFromUrl(uri),
        bytes: payload.bytes,
        contentType: payload.contentType,
        // Traffic accounting is wire-sized even when the stored payload was
        // repaired into a slightly larger, decodable image.
        size: sourceSize,
      ));
    }
    if (writes.isEmpty) return;
    await _store.writeBytesBatch(writes);
    // Native only reports a body it just downloaded, so the network is back.
    _networkAnswered();
    // Under a non-standard radar palette the body native just put in L1 is
    // the server's palette. The store keeps it as the recolour source, but
    // L1 must drop it so the next ask is served recoloured instead of
    // replaying the original.
    if (RadarPaletteTransform.active) {
      final poisoned = <String>[
        for (final tile in tiles)
          if (_isRadarTile(tile.url)) tile.url,
      ];
      if (poisoned.isNotEmpty) {
        await evict(poisoned);
      }
    }
    // Native necessarily saw the live response before it could report the
    // batch to Dart, and put that raw body in L1 immediately. Rewriting only
    // SQLite therefore left the malformed 35-byte empty GIF under the same L1
    // key: one request decoded garbage while a later L2 hit decoded the fixed
    // PNG, producing a patchwork raster. Overwrite only bodies that actually
    // changed; normal tiles already occupy L1 and need no platform transfer.
    await _injectNetworkRepairs(repaired);
    trace(
      () =>
          'network-fill count=${writes.length} bytes=${_bytes(downloaded)} '
          '${repaired.isEmpty ? '' : 'placeholder-normalized=${repaired.length} '}'
          'sample=${_urls([for (final write in writes) write.url])}',
    );
    unawaited(_usage?.record(down: downloaded, hit: false, saved: 0));
  }

  Future<void> _injectNetworkRepairs(List<MapLibreTile> repaired) async {
    if (repaired.isEmpty) return;
    try {
      for (var i = 0; i < repaired.length; i += _injectChunk) {
        final end = math.min(i + _injectChunk, repaired.length);
        await injectMapLibreTiles(repaired.sublist(i, end));
      }
      trace(() => 'network-repair injected=${repaired.length}');
    } catch (error, stackTrace) {
      // Persistence is still useful when no map channel is attached. A later
      // demand read or warm will inject the already-repaired L2 body.
      Log.handle(error, stackTrace, 'MapTileCache network repair');
    }
  }

  /// Pushes the cached bodies for [urls] into native memory, skipping whatever
  /// native already holds.
  ///
  /// Returns the injected count and the requested URLs still resident after
  /// the operation. Safe to call often — the resident probes are strings-only
  /// round-trips, so a repeat warm of the same frame costs almost nothing.
  ///
  /// When [fillUntil] is non-zero, injection runs in [fillUntil]'s **fill
  /// mode**: [urls] must be ordered most-wanted first, and the loop stops once
  /// the native mirror is estimated to be at `fillUntil × limit` — so a
  /// timeline can top the mirror up outward from the current frame until it is
  /// nearly full and then stop, instead of over-filling into a native LRU trim
  /// (which would evict the very frames just injected).
  ///
  /// [refreshResident] is reserved for a hidden → visible edge. It treats the
  /// named URLs as candidates even when native reports them present, allowing
  /// a repaired L2 image to overwrite an undecodable body under the same key.
  Future<TileWarmResult> warm(
    List<String> urls, {
    double fillUntil = 0,
    bool refreshResident = false,
    bool Function()? shouldContinue,
  }) async {
    // A set preserves insertion order: priority survives while duplicate URLs
    // do not waste a native probe or a tile-body transfer.
    final wanted = <String>{
      for (final url in urls)
        if (_isTile(url)) url,
    }.toList(growable: false);
    if (wanted.isEmpty) return (injected: 0, resident: <String>{});
    if (shouldContinue?.call() == false) {
      // Checked before the probe, not only inside it. A superseded schedule
      // used to spend its full probe first — a device trace caught one paying
      // 548 ms over 5,632 URLs and then reporting `cancelled before-l2`,
      // having done nothing but delay the fill that replaced it.
      trace(() => 'warm cancelled before-probe wanted=${wanted.length}');
      return (injected: 0, resident: <String>{});
    }
    final traceId = ++_traceSequence;
    final elapsed = Stopwatch()..start();
    trace(
      () =>
          'warm#$traceId start wanted=${wanted.length} '
          'fill=${fillUntil > 0 ? fillUntil.toStringAsFixed(2) : 'all'} '
          'refresh=$refreshResident '
          'sample=${_urls(wanted)}',
    );
    try {
      // A hidden native surface can retain bytes which ImageIO already proved
      // undecodable. On its one return-edge refresh, L1 presence is therefore
      // not proof of a usable hit: read the same URLs from L2 and overwrite
      // them after [_tileFromCache] repairs the server's empty placeholder.
      final missing = refreshResident
          ? wanted
          : await _missingFromL1(wanted, shouldContinue: shouldContinue);
      final probe = refreshResident
          ? 'refresh=${missing.length}'
          : 'l1-hit=${wanted.length - missing.length} '
                'l1-miss=${missing.length}';
      trace(
        () => 'warm#$traceId probe $probe dt=${elapsed.elapsedMilliseconds}ms',
      );
      if (missing.isEmpty) {
        trace(
          () =>
              'warm#$traceId done injected=0 resident=${wanted.length}/'
              '${wanted.length} dt=${elapsed.elapsedMilliseconds}ms',
        );
        return (injected: 0, resident: wanted.toSet());
      }
      if (shouldContinue?.call() == false) {
        final absent = missing.toSet();
        trace(() => 'warm#$traceId cancelled before-l2');
        return (
          injected: 0,
          resident: {
            for (final url in wanted)
              if (!absent.contains(url)) url,
          },
        );
      }
      if (fillUntil > 0) {
        final fill = await _injectFillFromStore(
          missing,
          fillUntil,
          shouldContinue: shouldContinue,
          traceId: traceId,
        );
        trace(
          () =>
              'warm#$traceId l2-hit=${fill.hits} '
              'l2-miss=${fill.scanned - fill.hits} '
              'bytes=${_bytes(fill.bytes)} '
              'scanned=${fill.scanned}/${missing.length} '
              'dt=${elapsed.elapsedMilliseconds}ms',
        );
        // Probed, never inferred. A URL this fill never read can still have
        // become resident: MapLibre downloads the mounted frames' tiles itself
        // and those bodies enter L1 behind this loop's back. Narrowing the
        // probe to what the fill touched under-reports the working set, and the
        // next warm then computes its eviction from a set that is missing
        // exactly the tiles native just fetched.
        final resident = await _residentSubset(wanted);
        trace(
          () =>
              'warm#$traceId done injected=${fill.injected} '
              'resident=${resident.length}/${wanted.length} '
              'dt=${elapsed.elapsedMilliseconds}ms',
        );
        return (injected: fill.injected, resident: resident);
      }
      // Don't bump last-used for a speculative warm: a frame the user scrubbed
      // past must not outrank one they actually looked at. Planted rows are
      // never warmed — only a demand may hand one over, and only after asking
      // the network (see the class doc).
      final hits = await _readTiles(missing, touch: false, accept: _notPlanted);
      trace(
        () =>
            'warm#$traceId l2-hit=${hits.length} '
            'l2-miss=${missing.length - hits.length} '
            'bytes=${_bytes(_binaryBytes(hits.values))} '
            'dt=${elapsed.elapsedMilliseconds}ms',
      );
      if (shouldContinue?.call() == false || hits.isEmpty) {
        final resident = await _residentSubset(wanted);
        trace(
          () =>
              'warm#$traceId ${hits.isEmpty ? 'cold' : 'cancelled'} '
              'resident=${resident.length}/${wanted.length} '
              'dt=${elapsed.elapsedMilliseconds}ms',
        );
        return (injected: 0, resident: resident);
      }
      // SQLite's IN query has no row-order guarantee. Rebuild from [missing],
      // otherwise fill mode can inject a far frame first and stop before the
      // centre frame even though the caller supplied the correct priority.
      final tiles = await _tilesFromCache([
        for (final url in missing)
          if (hits[url] case final entry?) (url, entry),
      ]);
      final injected = await _injectAll(
        tiles,
        shouldContinue: shouldContinue,
        traceId: traceId,
      );
      final resident = await _residentSubset(wanted);
      trace(
        () =>
            'warm#$traceId done injected=$injected '
            'resident=${resident.length}/${wanted.length} '
            'dt=${elapsed.elapsedMilliseconds}ms',
      );
      return (injected: injected, resident: resident);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'MapTileCache.warm');
      final resident = await _residentSubset(wanted);
      trace(
        () =>
            'warm#$traceId error=${error.runtimeType} '
            'resident=${resident.length}/${wanted.length} '
            'dt=${elapsed.elapsedMilliseconds}ms',
      );
      return (injected: 0, resident: resident);
    }
  }

  Future<Set<String>> _residentSubset(List<String> wanted) async {
    final missing = (await _missingFromL1(wanted)).toSet();
    return {
      for (final url in wanted)
        if (!missing.contains(url)) url,
    };
  }

  /// Probes a potentially huge candidate set without monopolising the native
  /// platform thread. Ordering is retained because fill mode uses it as its
  /// centre-out priority.
  Future<List<String>> _missingFromL1(
    List<String> wanted, {
    bool Function()? shouldContinue,
  }) async {
    final missing = <String>[];
    var messages = 0;
    for (var i = 0; i < wanted.length; i += _probeChunk) {
      final end = math.min(i + _probeChunk, wanted.length);
      if (shouldContinue?.call() == false) {
        // Before the message, so a cancellation that lands mid-sweep costs the
        // chunk in flight rather than the chunk after it as well.
        missing.addAll(wanted.sublist(i));
        break;
      }
      missing.addAll(await mapLibreTilesMissing(wanted.sublist(i, end)));
      if (shouldContinue?.call() == false) {
        // Unprobed URLs are conservatively unknown/missing. That keeps the
        // returned resident set truthful while letting a hidden surface stop
        // before another multi-thousand-URL platform pass.
        missing.addAll(wanted.sublist(end));
        break;
      }
      messages++;
      if (end < wanted.length && messages % _messagesPerSlice == 0) {
        await Future<void>.delayed(_cooperativePause);
      }
    }
    return missing;
  }

  /// The requested URLs native currently holds in its in-process mirror.
  ///
  /// This is intentionally a strings-only probe. Raster timelines use it to
  /// keep the previous timestamp visible until every tile needed by the next
  /// frame has arrived, without shipping image bodies over the channel again.
  Future<Set<String>> residentUrls(Iterable<String> urls) {
    final wanted = <String>{
      for (final url in urls)
        if (_isTile(url)) url,
    }.toList(growable: false);
    if (wanted.isEmpty) return Future<Set<String>>.value(<String>{});
    return _residentSubset(wanted);
  }

  /// Injects every [tiles] in fixed chunks.
  ///
  /// Chunked because warming a wide band of frames is megabytes of image data,
  /// and one giant message would occupy the platform channel long enough to be
  /// felt by whatever gesture is in progress.
  Future<int> _injectAll(
    List<MapLibreTile> tiles, {
    bool Function()? shouldContinue,
    required int traceId,
  }) async {
    var injected = 0;
    var messages = 0;
    for (var i = 0; i < tiles.length; i += _injectChunk) {
      if (shouldContinue?.call() == false) break;
      final end = math.min(i + _injectChunk, tiles.length);
      final chunk = tiles.sublist(i, end);
      final usage = await injectMapLibreTiles(chunk);
      injected += end - i;
      trace(
        () =>
            'warm#$traceId inject count=${chunk.length} '
            'bytes=${_bytes(_tileBytes(chunk))} '
            '${_formatUsage(usage)}',
      );
      messages++;
      if (end < tiles.length && messages % _messagesPerSlice == 0) {
        await Future<void>.delayed(_cooperativePause);
      }
    }
    return injected;
  }

  /// Reads L2 and injects it in priority order until the mirror is estimated to
  /// hold `fillUntil × cap` bytes, then stops without reading the cold tail.
  ///
  /// The estimate is the last `injectTiles` echo plus the bytes this side is
  /// about to send. Overshooting native's cap invokes its LRU while the fill is
  /// still running, which can evict an earlier, higher-priority frame to make
  /// room for a later one. When a chunk straddles the goal it is split and only
  /// the fitting prefix is sent.
  Future<({int injected, int hits, int scanned, int bytes})>
  _injectFillFromStore(
    List<String> missing,
    double fillUntil, {
    bool Function()? shouldContinue,
    required int traceId,
  }) async {
    var cap = (_memoryLimit * fillUntil).floor();
    if (cap <= 0) return (injected: 0, hits: 0, scanned: 0, bytes: 0);
    var used = 0; // No pre-inject usage query — start at the optimistic 0.
    var injected = 0;
    var l2Hits = 0;
    var scanned = 0;
    var l2Bytes = 0;
    var messages = 0;

    outer:
    for (var readAt = 0; readAt < missing.length; readAt += _fillReadChunk) {
      if (shouldContinue?.call() == false || used >= cap) break;
      final readEnd = math.min(readAt + _fillReadChunk, missing.length);
      final urls = missing.sublist(readAt, readEnd);
      final hits = await _readTiles(urls, touch: false, accept: _notPlanted);
      scanned += urls.length;
      l2Hits += hits.length;
      l2Bytes += _binaryBytes(hits.values);
      if (shouldContinue?.call() == false) break;

      // SQLite does not preserve IN-query order. The chunk loop below
      // rebuilds each bounded slice from [urls] — keeping centre-out frame
      // priority intact — and recolours it before injection, so a fill never
      // plants server-palette echo under a palette switch.
      for (var tileAt = 0; tileAt < urls.length; tileAt += _injectChunk) {
        if (shouldContinue?.call() == false || used >= cap) break outer;
        final tileEnd = math.min(tileAt + _injectChunk, urls.length);
        final chunkUrls = urls.sublist(tileAt, tileEnd);
        var chunk = await _tilesFromCache([
          for (final url in chunkUrls)
            if (hits[url] case final entry?) (url, entry),
        ]);
        if (chunk.isEmpty) continue;
        var chunkBytes = _tileBytes(chunk);
        var reachedTarget = false;
        if (used + chunkBytes > cap) {
          final fits = <MapLibreTile>[];
          var size = 0;
          for (final tile in chunk) {
            if (used + size + tile.data.length > cap) break;
            fits.add(tile);
            size += tile.data.length;
          }
          if (fits.isEmpty) break outer;
          chunk = fits;
          chunkBytes = size;
          reachedTarget = true;
        }
        final usage = await injectMapLibreTiles(chunk);
        used = usage?.used ?? used + chunkBytes;
        if (usage != null && usage.limit > 0) {
          cap = (usage.limit * fillUntil).floor();
        }
        injected += chunk.length;
        trace(
          () =>
              'warm#$traceId inject count=${chunk.length} '
              'bytes=${_bytes(chunkBytes)} ${_formatUsage(usage)} '
              'target=${_bytes(cap)}',
        );
        messages++;
        if (messages % _messagesPerSlice == 0) {
          await Future<void>.delayed(_cooperativePause);
        }
        if (reachedTarget) break outer;
      }
    }
    return (injected: injected, hits: l2Hits, scanned: scanned, bytes: l2Bytes);
  }

  /// Stores [bytes] for [url] directly (a body the app fetched itself).
  Future<void> put(String url, Uint8List bytes, {String? contentType}) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !EtagInterceptor.isImmutableTile(uri)) return;
    final payload = _safeRasterPayload(bytes, contentType);
    await _store.writeBytesBatch([
      (
        url: tileCacheKey(url),
        etag: EtagInterceptor.etagFromUrl(uri),
        bytes: payload.bytes,
        contentType: payload.contentType,
        size: bytes.length,
      ),
    ]);
  }

  /// Aborts in-flight native tile HTTP whose URL contains one of [urlContains].
  ///
  /// **Always scope this.** An unscoped cancel takes the basemap and the frame
  /// the user is actually looking at down with the abandoned ones, which reads
  /// as a stall rather than a speed-up.
  Future<void> cancelFetches({List<String> urlContains = const []}) async {
    trace(
      () =>
          'cancel-fetch patterns=${urlContains.length} '
          'sample=${_urls(urlContains)}',
    );
    // A download cancelled here was abandoned, not failed. When MapLibre asks
    // for one of these tiles again, that is the second ask of a fetch nobody
    // let finish — and taking it over would download, through Dio on this
    // isolate and with nothing able to cancel it, exactly the tiles the
    // abandon was shedding.
    _forgetUnanswered(urlContains);
    await cancelMapLibreTileFetches(urlContains: urlContains);
  }

  /// Drops the [_unanswered] tiles a cancel of [urlContains] covers — every
  /// one for an unscoped cancel, as native cancels everything then.
  void _forgetUnanswered(List<String> urlContains) {
    if (urlContains.isEmpty) {
      _unanswered.clear();
      return;
    }
    _unanswered.removeWhere(
      (url) => urlContains.any((pattern) => url.contains(pattern)),
    );
  }

  /// Drops tiles matching [urlContains] from native's mirror (bytes stay in
  /// SQLite — this only reclaims memory).
  Future<void> evict(List<String> urlContains) async {
    trace(
      () =>
          'evict patterns=${urlContains.length} '
          'scope=${urlContains.isEmpty ? 'all' : _urls(urlContains)}',
    );
    await evictMapLibreTiles(urlContains);
  }

  /// Drops every radar echo tile from the native mirror, whichever surface
  /// put it there. The local store keeps the originals; the next serve comes
  /// back through [_tileFromCache] and is recoloured for the palette now in
  /// effect. Called on every palette change, including when the active layer
  /// is not currently drawing radar (an earlier underlay may still be cached).
  Future<void> evictRadarTiles() => evict(const ['${ApiPaths.tiles}/radar/']);

  /// [EtagCacheStore.readBytesBatch] for tile URLs: each row is looked up
  /// under its [tileCacheKey] and handed back under the URL asked for, which
  /// is the one native and the warm path have to keep.
  Future<Map<String, CachedBytes>> _readTiles(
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
    final rows = await _store.readBytesBatch(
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

  static int _tileBytes(Iterable<MapLibreTile> tiles) =>
      tiles.fold(0, (sum, tile) => sum + tile.data.length);

  static int _binaryBytes(Iterable<CachedBytes> entries) =>
      entries.fold(0, (sum, entry) => sum + entry.bytes.length);

  /// Builds the tile to hand to native for [url].
  ///
  /// When a non-standard radar palette is active the echo is recoloured
  /// here — the one point every serve path (demand, warm, fill) funnels
  /// through, so the map never sees the server's palette under a palette
  /// switch. The stored bytes stay original; a failed recolour falls back
  /// to them rather than leaving the viewport empty.
  Future<MapLibreTile> _tileFromCache(String url, CachedBytes entry) async {
    final payload = _safeRasterPayload(entry.bytes, entry.contentType);
    if (RadarPaletteTransform.active &&
        _isRadarTile(url) &&
        payload.bytes.isNotEmpty) {
      final forged = await RadarPaletteTransform.recolor(payload.bytes);
      if (forged != null) {
        return MapLibreTile(
          url: url,
          data: forged,
          contentType: 'image/png',
          etag: entry.etag,
        );
      }
    }
    return MapLibreTile(
      url: url,
      data: payload.bytes,
      contentType: payload.contentType,
      etag: entry.etag,
    );
  }

  /// [_tileFromCache] for a batch, in parallel — the recolour gate caps how
  /// many run at once, so a viewport of echo tiles does not serialise.
  Future<List<MapLibreTile>> _tilesFromCache(
    Iterable<(String, CachedBytes)> entries,
  ) async {
    // Future.wait preserves the input order even though recolouring takes a
    // different time per tile. Warm/fill inject from this list in order, and
    // the caller's centre-out priority depends on it staying that way.
    return Future.wait([
      for (final (url, entry) in entries) _tileFromCache(url, entry),
    ]);
  }

  static bool _isRadarTile(String url) =>
      url.contains('${ApiPaths.tiles}/radar/');

  /// The radar endpoint uses this exact 35-byte body as an empty tile while
  /// declaring it `image/webp`. It resembles a 1x1 GIF but has no colour
  /// table, so Apple's ImageIO rejects it. A wide L1 warm can otherwise feed
  /// thousands of identical failures into MapLibre's decode workers when the
  /// map surface returns, starving rendering without a Dart exception.
  ///
  /// Match the whole body, not merely the GIF header: valid GIF tiles must
  /// remain byte-for-byte untouched. The second exact match upgrades the
  /// accidentally shipped opaque-black placeholder from the first repair.
  /// Existing L2 rows are repaired when read, while new network/app writes
  /// persist the transparent replacement.
  static ({Uint8List bytes, String? contentType}) _safeRasterPayload(
    Uint8List bytes,
    String? contentType,
  ) {
    if (!_bytesEqual(bytes, _malformedEmptyGif) &&
        !_bytesEqual(bytes, _opaqueBlackPlaceholderPng)) {
      return (bytes: bytes, contentType: contentType);
    }
    return (bytes: _transparentPng, contentType: 'image/png');
  }

  static bool _bytesEqual(Uint8List bytes, Uint8List expected) {
    if (bytes.length != expected.length) return false;
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != expected[i]) return false;
    }
    return true;
  }

  static final Uint8List _malformedEmptyGif = base64Decode(
    'R0lGODlhAQABAAAAACH5BAEAAAAALAAAAAABAAEAAAIBADs=',
  );

  /// The previous placeholder was valid PNG but its grayscale-alpha pixel was
  /// `(black, 255)`: fully opaque. MapLibre correctly stretched that one pixel
  /// across a whole tile, producing the large black rectangles seen on-map.
  static final Uint8List _opaqueBlackPlaceholderPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+'
    'A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  /// Valid 1x1 RGBA PNG whose pixel is `(0, 0, 0, 0)`.
  ///
  /// Keep the source string as the cache version. Dart hot reload preserves
  /// static field values, so comparing it before returning the decoded bytes
  /// also replaces the old placeholder without requiring a process restart.
  static const String _transparentPngBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUA'
      'AXpeqz8AAAAASUVORK5CYII=';
  static String? _transparentPngVersion;
  static Uint8List? _transparentPngBytes;

  static Uint8List get _transparentPng {
    if (_transparentPngVersion != _transparentPngBase64) {
      _transparentPngBytes = base64Decode(_transparentPngBase64);
      _transparentPngVersion = _transparentPngBase64;
    }
    return _transparentPngBytes!;
  }

  static String _bytes(int value) => value < 1024
      ? '${value}B'
      : value < 1024 * 1024
      ? '${(value / 1024).toStringAsFixed(1)}KiB'
      : '${(value / (1024 * 1024)).toStringAsFixed(1)}MiB';

  static String _formatUsage(TileMemoryUsage? usage) => usage == null
      ? 'l1-usage=unavailable'
      : 'l1-usage=${_bytes(usage.used)}/${_bytes(usage.limit)}';

  static String _urls(Iterable<String> urls) {
    final sample = <String>[];
    for (final url in urls) {
      final uri = Uri.tryParse(url);
      sample.add(uri == null ? url : uri.path);
      if (sample.length == 3) break;
    }
    return sample.isEmpty ? '-' : sample.join(',');
  }

  /// Memoised per frame directory: [warm] and [residentUrls] gate every URL
  /// they are handed through this, and a settled fill hands over 12k+ — each
  /// paid a `Uri.tryParse`, a `toString` and ten substring searches for an
  /// answer its `z/x/y` siblings had already established.
  ///
  /// Exact, because a plain `z/x/y.ext` tail cannot change the answer: the
  /// parse succeeds or fails on the scheme and authority, which the tail is
  /// not part of, and every marker in [EtagInterceptor.immutableAssetMarkers]
  /// ends in a letter followed by `/` — something a run of decimal digits can
  /// neither contain nor complete. Both halves are pinned by
  /// `tile_url_test.dart`.
  static final TileUrlMemo<bool> _isTileMemo = TileUrlMemo(_parseIsTile);

  static bool _isTile(String url) => _isTileMemo(url);

  static bool _parseIsTile(String url) {
    final uri = Uri.tryParse(url);
    return uri != null && EtagInterceptor.isImmutableTile(uri);
  }

  /// [_isTile] without the memo — the reference the memo must match.
  @visibleForTesting
  static bool parseIsTile(String url) => _parseIsTile(url);

  /// The memoised path, for the equivalence test.
  @visibleForTesting
  static bool isTileUrl(String url) => _isTile(url);
}
