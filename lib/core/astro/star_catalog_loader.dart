/// Loads the star catalogue shipped with the app.
library;

import 'package:astro/astro.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The catalogue is immutable, so one decode serves every open of the sky
/// chart — repeat opens used to re-read both gzipped assets, spawn an isolate
/// and rebuild 5,000+ star objects each time.
Future<StarCatalog>? _cached;

/// The bundled sky. A failed load is evicted so a reopen retries, keeping the
/// page's error/retry semantics.
Future<StarCatalog> loadStarCatalog() async {
  try {
    return await (_cached ??= _load());
  } catch (_) {
    _cached = null;
    rethrow;
  }
}

Future<StarCatalog> _load() async {
  final stars = await rootBundle.load('assets/astro/stars.bin.Z');
  final figures = await rootBundle.load('assets/astro/constellations.bin.Z');
  return StarCatalog.decode(
    stars.buffer.asUint8List(),
    figures.buffer.asUint8List(),
  );
}
