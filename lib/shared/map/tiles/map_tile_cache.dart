/// Dart's side of the MapLibre tile cache — the authority for tile bytes.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/cache/etag_cache_policy.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/network/region/tile_hosts.dart';
import 'package:dpip/shared/map/tiles/raster_placeholder_repair.dart';
import 'package:dpip/shared/map/tiles/tile_memory_mirror.dart';
import 'package:dpip/shared/map/tiles/tile_store_rows.dart';
import 'package:dpip/shared/map/tiles/tile_trace.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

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
  /// Whether the tile timing trace is written — see [tileTraceEnabled].
  static bool get traceEnabled => tileTraceEnabled;
  static set traceEnabled(bool value) => tileTraceEnabled = value;

  /// Emits one line of the tile timing trace — see [tileTrace].
  static void trace(String Function() message) => tileTrace(message);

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
       _plantedNetworkBudget = plantedNetworkBudget,
       _mirror = TileMemoryMirror(_store);

  final EtagCacheStore _store;
  // Not initializing formals: Dart has no private *named* parameter, and these
  // fields must stay private.
  // ignore: prefer_initializing_formals
  final NetworkUsageStore? _usage;
  final TileFetch? _fetch;
  final bool Function(String url)? _hostFailing;

  /// Native's in-process mirror (L1): the warm path, and its probes.
  final TileMemoryMirror _mirror;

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

  /// Binds this store as the tile authority and sizes the native mirror.
  ///
  /// The patterns come from [EtagCachePolicy.immutableAssetMarkers] — the same
  /// list [isStorableTileUrl] gates on — so native can never end up asking about
  /// a URL this store would refuse to keep.
  Future<void> install({
    int memoryBytes = TileMemoryMirror.defaultMemoryBytes,
  }) async {
    _mirror.memoryLimit = memoryBytes;
    await bindMapLibreTileCache(
      cacheablePatterns: EtagCachePolicy.immutableAssetMarkers,
      getBatch: _onGetBatch,
      putBatch: _onPutBatch,
    );
    await setMapLibreTileMemoryLimit(memoryBytes);
    tileTrace(() => 'config install limit=${formatTileBytes(memoryBytes)}');
  }

  /// Re-applies settings that can be sent before MapLibre's channel exists.
  ///
  /// Bootstrap binds the Dart handlers before the first platform map is
  /// created. Native pulls the URL patterns when it attaches, but the memory
  /// cap is a Dart-to-native setting and that early message can be lost. The
  /// scaffold calls this once it owns a live controller so L1 is really the
  /// configured 48 MB instead of native's 2 MB bootstrap default.
  Future<void> syncNativeConfiguration() async {
    await setMapLibreTileMemoryLimit(_mirror.memoryLimit);
    tileTrace(
      () => 'config live-sync limit=${formatTileBytes(_mirror.memoryLimit)}',
    );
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
    final wanted = urls.where(isStorableTileUrl).toList(growable: false);
    if (wanted.isEmpty) return const [];
    final ready = _ready;
    if (ready != null) {
      await ready.timeout(_readyWait, onTimeout: () {});
    }
    // Hit metering lives inside [EtagCacheStore.readBytesBatch] — never
    // double-count these serves here.
    final hits = await readTileRows(_store, wanted, accept: isDownloadedRow);
    final served = <String, MapLibreTile>{};
    for (final entry in hits.entries) {
      served[entry.key] = tileFromRow(entry.key, entry.value);
    }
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
    tileTrace(
      () =>
          'demand l1-miss=${wanted.length} '
          'l2-hit=${hits.length} l2-miss=${wanted.length - served.length} '
          '${planted.isEmpty ? '' : 'planted=${planted.length} '}'
          '${failedOver.isEmpty ? '' : 'failover=${failedOver.length} '}'
          'bytes=${formatTileBytes(totalTileBytes(served.values))} '
          'dt=${elapsed.elapsedMilliseconds}ms '
          'sample=${sampleTileUrls(wanted)}',
    );
    return served.values.toList();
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
    final bodies = await readTileRows(_store, fallback, accept: isPlantedRow);
    for (final entry in bodies.entries) {
      served[entry.key] = tileFromRow(entry.key, entry.value);
      _plantedInL1.add(entry.key);
    }
    tileTrace(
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
        if (body.isEmpty && !EtagCachePolicy.isBasemapPbf(uri)) continue;
        // Repaired like a store read: a radar placeholder must not reach
        // ImageIO in the form it rejects.
        final payload = repairRasterPlaceholder(body, null);
        final tile = MapLibreTile(
          url: url,
          data: payload.bytes,
          contentType: payload.contentType ?? 'application/octet-stream',
          etag: EtagCachePolicy.etagFromUrl(uri),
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
        await _mirror.injectRepairs(late);
      }),
    );
    tileTrace(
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
    tileTrace(() => 'failover network=${fresh.length}/${due.length}');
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
    tileTrace(() => 'planted evict-l1');
    unawaited(
      evict(const [ApiPaths.mapTilesV1])
          .catchError((Object error, StackTrace stackTrace) {
            Log.handle(error, stackTrace, 'MapTileCache planted evict');
          }),
    );
  }

  /// Only the basemap is ever planted; everything else skips the probe.
  static bool _mayBePlanted(String url) => url.contains(ApiPaths.mapTilesV1);

  /// Native downloaded tiles — persist and meter them.
  Future<void> _onPutBatch(List<MapLibreTile> tiles) async {
    final writes = <BinaryWrite>[];
    final repaired = <MapLibreTile>[];
    var downloaded = 0;
    for (final tile in tiles) {
      // Native delivered it, so a later ask for it is not a failed download.
      _unanswered.remove(tile.url);
      final uri = Uri.tryParse(tile.url);
      if (uri == null || !EtagCachePolicy.isImmutableTile(uri)) continue;
      // A 404 arrives as an empty body. For the basemap that is a deliberate
      // hole worth keeping (ocean / uncovered z-x-y is stable). For anything
      // else — a glyph range that momentarily failed, say — persisting
      // emptiness would serve a blank asset for the next seven days.
      if (tile.data.isEmpty && !EtagCachePolicy.isBasemapPbf(uri)) continue;
      final sourceSize = tile.sourceSize ?? tile.data.length;
      downloaded += sourceSize;
      final payload = repairRasterPlaceholder(tile.data, tile.contentType);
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
        etag: EtagCachePolicy.etagFromUrl(uri),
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
    // Native necessarily saw the live response before it could report the
    // batch to Dart, and put that raw body in L1 immediately. Rewriting only
    // SQLite therefore left the malformed 35-byte empty GIF under the same L1
    // key: one request decoded garbage while a later L2 hit decoded the fixed
    // PNG, producing a patchwork raster. Overwrite only bodies that actually
    // changed; normal tiles already occupy L1 and need no platform transfer.
    await _mirror.injectRepairs(repaired);
    tileTrace(
      () =>
          'network-fill count=${writes.length} bytes=${formatTileBytes(downloaded)} '
          '${repaired.isEmpty ? '' : 'placeholder-normalized=${repaired.length} '}'
          'sample=${sampleTileUrls([for (final write in writes) write.url])}',
    );
    unawaited(_usage?.record(down: downloaded, hit: false, saved: 0));
  }

  /// Pushes the cached bodies for [urls] into native memory, skipping whatever
  /// native already holds — see [TileMemoryMirror.warm].
  Future<TileWarmResult> warm(
    List<String> urls, {
    double fillUntil = 0,
    bool refreshResident = false,
    bool Function()? shouldContinue,
  }) => _mirror.warm(
    urls,
    fillUntil: fillUntil,
    refreshResident: refreshResident,
    shouldContinue: shouldContinue,
  );

  /// The requested URLs native currently holds in its in-process mirror — see
  /// [TileMemoryMirror.residentUrls].
  Future<Set<String>> residentUrls(Iterable<String> urls) =>
      _mirror.residentUrls(urls);

  /// Stores [bytes] for [url] directly (a body the app fetched itself).
  Future<void> put(String url, Uint8List bytes, {String? contentType}) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !EtagCachePolicy.isImmutableTile(uri)) return;
    final payload = repairRasterPlaceholder(bytes, contentType);
    await _store.writeBytesBatch([
      (
        url: tileCacheKey(url),
        etag: EtagCachePolicy.etagFromUrl(uri),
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
    tileTrace(
      () =>
          'cancel-fetch patterns=${urlContains.length} '
          'sample=${sampleTileUrls(urlContains)}',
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
    tileTrace(
      () =>
          'evict patterns=${urlContains.length} '
          'scope=${urlContains.isEmpty ? 'all' : sampleTileUrls(urlContains)}',
    );
    await evictMapLibreTiles(urlContains);
  }
}
