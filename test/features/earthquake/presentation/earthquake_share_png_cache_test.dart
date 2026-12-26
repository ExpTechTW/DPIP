import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:dpip/features/earthquake/domain/report/earthquake_report_snapshot.dart';
import 'package:dpip/features/earthquake/domain/share/earthquake_share_input_v3.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_png_cache.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('v3 isolates package, profile, scale, report and render options', () {
    EarthquakeShareInputV3 adapt(String id) => adaptEarthquakeShareSnapshotV3(
      CoreEarthquakeReportSnapshot.decode(
        File(
          'test/features/earthquake/domain/fixtures/share_input_v3/raw/$id.json',
        ).readAsBytesSync(),
        requestedReportId: id,
      ),
    );
    final modern = adapt('113019-2024-0403-075809');
    final legacy = adapt('105006-2016-0206-035726');
    final cache = EarthquakeSharePngCache<EarthquakeShareRenderKey>();
    EarthquakeShareRenderKey key(
      EarthquakeShareInputV3 input, {
      String revision = 'current',
      String assets = 'manifest',
      String profile = 'production',
      EqTheme theme = EqTheme.light,
      EqShareFormat format = EqShareFormat.story9By16,
      EqMapMode mode = EqMapMode.stations,
      Locale locale = const Locale('zh', 'TW'),
    }) => earthquakeShareRenderKey(
      input,
      format: format,
      mode: mode,
      theme: theme,
      locale: locale,
      renderer: (revision: revision, assets: assets, profile: profile),
    );
    final modernBytes = Uint8List(1);
    final legacyBytes = Uint8List(2);
    cache.store(key(modern), modernBytes);
    expect(cache.lookup(key(legacy)), isNull);
    cache.store(key(legacy), legacyBytes);
    expect(key(legacy).schemaVersion, 3);
    expect(key(legacy).snapshot.contentSha256, legacy.contentSha256);
    for (final other in [
      key(adapt('088043-1999-0921-014715')),
      key(legacy, revision: 'previous'),
      key(legacy, assets: 'changed'),
      key(legacy, profile: 'qa'),
      key(legacy, format: EqShareFormat.landscape16By9),
      key(legacy, mode: EqMapMode.towns),
      key(legacy, theme: EqTheme.dark),
      key(legacy, locale: const Locale('en', 'US')),
    ]) {
      expect(cache.lookup(other), isNull);
    }
    expect(
      cache.lookup(key(adapt('105006-2016-0206-035726'))),
      same(legacyBytes),
    );
    expect(cache.lookup(key(modern)), same(modernBytes));
  });

  test(
    'retains at most fourteen images and evicts the least recently used',
    () {
      final cache = EarthquakeSharePngCache<int>();
      for (var key = 0; key < 14; key++) {
        cache.store(key, Uint8List(1));
      }
      expect(cache.lookup(0), isNotNull);
      cache.store(14, Uint8List(1));
      expect(cache.lookup(1), isNull);
      expect(cache.lookup(0), isNotNull);
      expect(cache.lookup(14), isNotNull);
    },
  );

  test(
    'counts compressed bytes across entries and rejects oversized images',
    () {
      final cache = EarthquakeSharePngCache<String>();
      const mib = 1024 * 1024;
      final a = Uint8List(3 * mib);
      final b = Uint8List(5 * mib);
      cache.store('a', a);
      cache.store('b', b);
      expect(cache.lookup('a'), same(a));
      cache.store('c', Uint8List(mib));
      expect(cache.lookup('b'), isNull);
      expect(cache.lookup('a'), same(a));
      cache.store('large', Uint8List(8 * mib + 1));
      expect(cache.lookup('large'), isNull);
      expect(cache.lookup('c'), isNotNull);
      cache.clear();
      expect(cache.lookup('a'), isNull);
      expect(cache.lookup('c'), isNull);
    },
  );
}
