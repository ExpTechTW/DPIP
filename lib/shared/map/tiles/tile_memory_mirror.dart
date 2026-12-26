/// Native's in-process tile mirror (L1), and the warm path that fills it.
library;

import 'dart:math' as math;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/shared/map/tiles/tile_store_rows.dart';
import 'package:dpip/shared/map/tiles/tile_trace.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// What one L1 warm actually accomplished.
///
/// [resident] is probed after injection rather than inferred from the request:
/// the SQLite store may miss, another consumer may have displaced an entry, or
/// native may have trimmed at its byte cap.
typedef TileWarmResult = ({int injected, Set<String> resident});

/// Reads tile bodies out of [EtagCacheStore] (L2) and injects them into the
/// memory MapLibre resolves tiles from (L1), ahead of the frame that needs them.
///
/// Holds no bytes and no list of what is resident: native trims on its own, so
/// every answer about L1 is probed.
class TileMemoryMirror {
  TileMemoryMirror(this._store);

  final EtagCacheStore _store;

  static int _traceSequence = 0;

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

  /// The cap `MapTileCache.install` sized the mirror with — remembered so a
  /// fill warm can estimate how much it may inject without overshooting into a
  /// trim.
  int memoryLimit = defaultMemoryBytes;

  /// Overwrites the bodies native holds under these URLs. Losing the injection
  /// is logged, not thrown: the store has the same bodies.
  Future<void> injectRepairs(List<MapLibreTile> repaired) async {
    if (repaired.isEmpty) return;
    try {
      for (var i = 0; i < repaired.length; i += _injectChunk) {
        final end = math.min(i + _injectChunk, repaired.length);
        await injectMapLibreTiles(repaired.sublist(i, end));
      }
      tileTrace(() => 'network-repair injected=${repaired.length}');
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
        if (isStorableTileUrl(url)) url,
    }.toList(growable: false);
    if (wanted.isEmpty) return (injected: 0, resident: <String>{});
    if (shouldContinue?.call() == false) {
      // Checked before the probe, not only inside it. A superseded schedule
      // used to spend its full probe first — a device trace caught one paying
      // 548 ms over 5,632 URLs and then reporting `cancelled before-l2`,
      // having done nothing but delay the fill that replaced it.
      tileTrace(() => 'warm cancelled before-probe wanted=${wanted.length}');
      return (injected: 0, resident: <String>{});
    }
    final traceId = ++_traceSequence;
    final elapsed = Stopwatch()..start();
    tileTrace(
      () =>
          'warm#$traceId start wanted=${wanted.length} '
          'fill=${fillUntil > 0 ? fillUntil.toStringAsFixed(2) : 'all'} '
          'refresh=$refreshResident '
          'sample=${sampleTileUrls(wanted)}',
    );
    try {
      // A hidden native surface can retain bytes which ImageIO already proved
      // undecodable. On its one return-edge refresh, L1 presence is therefore
      // not proof of a usable hit: read the same URLs from L2 and overwrite
      // them after [tileFromRow] repairs the server's empty placeholder.
      final missing = refreshResident
          ? wanted
          : await _missingFromL1(wanted, shouldContinue: shouldContinue);
      final probe = refreshResident
          ? 'refresh=${missing.length}'
          : 'l1-hit=${wanted.length - missing.length} '
                'l1-miss=${missing.length}';
      tileTrace(
        () => 'warm#$traceId probe $probe dt=${elapsed.elapsedMilliseconds}ms',
      );
      if (missing.isEmpty) {
        tileTrace(
          () =>
              'warm#$traceId done injected=0 resident=${wanted.length}/'
              '${wanted.length} dt=${elapsed.elapsedMilliseconds}ms',
        );
        return (injected: 0, resident: wanted.toSet());
      }
      if (shouldContinue?.call() == false) {
        final absent = missing.toSet();
        tileTrace(() => 'warm#$traceId cancelled before-l2');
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
        tileTrace(
          () =>
              'warm#$traceId l2-hit=${fill.hits} '
              'l2-miss=${fill.scanned - fill.hits} '
              'bytes=${formatTileBytes(fill.bytes)} '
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
        tileTrace(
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
      // the network (see `MapTileCache`).
      final hits = await readTileRows(
        _store,
        missing,
        touch: false,
        accept: isDownloadedRow,
      );
      tileTrace(
        () =>
            'warm#$traceId l2-hit=${hits.length} '
            'l2-miss=${missing.length - hits.length} '
            'bytes=${formatTileBytes(totalRowBytes(hits.values))} '
            'dt=${elapsed.elapsedMilliseconds}ms',
      );
      if (shouldContinue?.call() == false || hits.isEmpty) {
        final resident = await _residentSubset(wanted);
        tileTrace(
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
      final tiles = [
        for (final url in missing)
          if (hits[url] case final entry?) tileFromRow(url, entry),
      ];
      final injected = await _injectAll(
        tiles,
        shouldContinue: shouldContinue,
        traceId: traceId,
      );
      final resident = await _residentSubset(wanted);
      tileTrace(
        () =>
            'warm#$traceId done injected=$injected '
            'resident=${resident.length}/${wanted.length} '
            'dt=${elapsed.elapsedMilliseconds}ms',
      );
      return (injected: injected, resident: resident);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'MapTileCache.warm');
      final resident = await _residentSubset(wanted);
      tileTrace(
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
        if (isStorableTileUrl(url)) url,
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
      tileTrace(
        () =>
            'warm#$traceId inject count=${chunk.length} '
            'bytes=${formatTileBytes(totalTileBytes(chunk))} '
            '${formatTileMemoryUsage(usage)}',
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
    var cap = (memoryLimit * fillUntil).floor();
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
      final hits = await readTileRows(
        _store,
        urls,
        touch: false,
        accept: isDownloadedRow,
      );
      scanned += urls.length;
      l2Hits += hits.length;
      l2Bytes += totalRowBytes(hits.values);
      if (shouldContinue?.call() == false) break;

      // SQLite does not preserve IN-query order. Rebuild this bounded batch
      // from [urls], keeping centre-out frame priority intact.
      final tiles = [
        for (final url in urls)
          if (hits[url] case final entry?) tileFromRow(url, entry),
      ];
      for (var tileAt = 0; tileAt < tiles.length; tileAt += _injectChunk) {
        if (shouldContinue?.call() == false || used >= cap) break outer;
        final tileEnd = math.min(tileAt + _injectChunk, tiles.length);
        var chunk = tiles.sublist(tileAt, tileEnd);
        var chunkBytes = totalTileBytes(chunk);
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
        tileTrace(
          () =>
              'warm#$traceId inject count=${chunk.length} '
              'bytes=${formatTileBytes(chunkBytes)} ${formatTileMemoryUsage(usage)} '
              'target=${formatTileBytes(cap)}',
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
}
