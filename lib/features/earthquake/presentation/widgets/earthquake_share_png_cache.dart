import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:dpip/features/earthquake/domain/share/earthquake_share_input_v3.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';

typedef _SnapshotKey = ({
  String reportId,
  String bodySha256,
  String contentSha256,
});

typedef EarthquakeShareRenderKey = ({
  _SnapshotKey snapshot,
  int schemaVersion,
  ({String revision, String assets, String profile}) renderer,
  EqShareFormat format,
  EqMapMode mode,
  EqTheme theme,
  Locale locale,
});

/// Canonical content includes the intensity scale and normalized readings.
/// Keep the same identity for queued renders and successfully decoded PNGs.
EarthquakeShareRenderKey earthquakeShareRenderKey(
  EarthquakeShareInputV3 input, {
  required EqShareFormat format,
  required EqMapMode mode,
  required EqTheme theme,
  required Locale locale,
  ({String revision, String assets, String profile}) renderer =
      ReportPicture.cacheIdentity,
}) => (
  snapshot: (
    reportId: input.snapshot.reportId,
    bodySha256: input.snapshot.bodySha256,
    contentSha256: input.contentSha256,
  ),
  schemaVersion: 3,
  renderer: renderer,
  format: format,
  mode: mode,
  theme: theme,
  locale: locale,
);

/// Stores successful, Dart-owned compressed PNGs for one sharing sheet.
final class EarthquakeSharePngCache<Key> {
  static const _maxEntries = 14;
  static const _maxBytes = 8 * 1024 * 1024;

  final _images = <Key, Uint8List>{};
  int _bytes = 0;

  Uint8List? lookup(Key key) {
    final png = _images.remove(key);
    if (png != null) _images[key] = png;
    return png;
  }

  void store(Key key, Uint8List png) {
    if (png.lengthInBytes > _maxBytes) return;
    final previous = _images.remove(key);
    _bytes -= previous?.lengthInBytes ?? 0;
    while (_images.length >= _maxEntries ||
        _bytes + png.lengthInBytes > _maxBytes) {
      _bytes -= _images.remove(_images.keys.first)!.lengthInBytes;
    }
    _images[key] = png;
    _bytes += png.lengthInBytes;
  }

  void clear() {
    _images.clear();
    _bytes = 0;
  }
}
