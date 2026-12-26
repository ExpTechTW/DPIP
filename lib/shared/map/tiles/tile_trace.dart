/// The timing trace of the map tile path, and how it writes sizes and URLs.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:maplibre_gl/maplibre_gl.dart';

/// Temporary, code-owned switch for the tile timing trace.
///
/// Keep this off in normal development: cache tracing deliberately adds
/// probes and log writes to the hottest map path. Turn it on only while
/// reproducing a raster flicker, then search the app log for `TILE TRACE`.
/// [kDebugMode] below is a second hard gate, so changing this cannot make a
/// release build persist tile URLs or pay the diagnostic overhead.
bool tileTraceEnabled = false;

/// Emits one line in a stable format shared by cache, warmer and timeline.
///
/// The message is a callback, not a string. These calls sit on the demand and
/// warm paths — several per crossed frame, one per injection chunk — and an
/// eager argument is built before the call can decline it: a release build
/// interpolated every line, summed the bytes of every tile in the chunk to do
/// it, and then threw the result away. [kDebugMode] is a compile-time
/// constant, so with a callback the whole thing folds out of a release build.
void tileTrace(String Function() message) {
  if (!kDebugMode || !tileTraceEnabled) return;
  Log.debug('TILE TRACE ${message()}');
}

/// [value] bytes in the largest unit that keeps it readable.
String formatTileBytes(int value) => value < 1024
    ? '${value}B'
    : value < 1024 * 1024
    ? '${(value / 1024).toStringAsFixed(1)}KiB'
    : '${(value / (1024 * 1024)).toStringAsFixed(1)}MiB';

/// What native reports its mirror holds, against its cap.
String formatTileMemoryUsage(TileMemoryUsage? usage) => usage == null
    ? 'l1-usage=unavailable'
    : 'l1-usage=${formatTileBytes(usage.used)}/${formatTileBytes(usage.limit)}';

/// The first three of [urls], without their hosts.
String sampleTileUrls(Iterable<String> urls) {
  final sample = <String>[];
  for (final url in urls) {
    final uri = Uri.tryParse(url);
    sample.add(uri == null ? url : uri.path);
    if (sample.length == 3) break;
  }
  return sample.isEmpty ? '-' : sample.join(',');
}
