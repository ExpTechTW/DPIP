import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/region/api_region.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/network/region/tile_hosts.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/weather/data/frame_tile_api.dart';
import 'package:dpip/shared/map/layers/map_layer.dart';
import 'package:dpip/shared/map/layers/raster_timeline/frame_series.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Dio adapter that records requested URLs and answers a fixed JSON body.
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter({this.body = '[1783360200, 600]'});

  final String body;
  final List<String> urls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    urls.add(options.uri.toString());
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('FrameTileApi.framesFromList', () {
    test('decodes delta-seconds and returns them newest first', () {
      // [baseSec, +600, +600] → 1783360200, 1783360800, 1783361400 (10-min steps)
      expect(FrameTileApi.framesFromList([1783360200, 600, 600]), [
        '1783361400',
        '1783360800',
        '1783360200',
      ]);
    });

    test('decodes delta-millis (QPESUMS) the same way', () {
      // [baseMs, +600000, +600000] → 1786208400000, 1786209000000,
      // 1786209600000 (10-min steps)
      expect(FrameTileApi.framesFromList([1786208400000, 600000, 600000]), [
        '1786209600000',
        '1786209000000',
        '1786208400000',
      ]);
    });

    test('an empty list yields no frames', () {
      expect(FrameTileApi.framesFromList(const []), isEmpty);
    });

    test('a single-frame list is just the base timestamp', () {
      expect(FrameTileApi.framesFromList([1783360200]), ['1783360200']);
    });

    test('frame ids keep their digit width, usable straight in a tile URL', () {
      final seconds = FrameTileApi.framesFromList([1783360200, 600]);
      expect(seconds.first.length, 10);
      final millis = FrameTileApi.framesFromList([1786208400000, 600000]);
      expect(millis.first.length, 13);
    });
  });

  group('FrameTileApi.windFramesFromList', () {
    test('pairs each valid time with its own cycle, newest first', () {
      expect(
        FrameTileApi.windFramesFromList([
          {'t': 1783360200, 'c': 1783339200},
          {'t': 1783367400, 'c': 1783360800},
          {'t': 1783363800, 'c': 1783360800},
        ]),
        [
          '1783367400@1783360800',
          '1783363800@1783360800',
          '1783360200@1783339200',
        ],
      );
    });

    // Two six-hourly runs that both reach 1783360200. A cycle is when a run
    // starts, so both are before the valid time they forecast.
    const olderCycle = 1783317600;
    const newerCycle = 1783339200;

    test('keeps only the newer model cycle when valid times tie', () {
      for (final rows in [
        [
          {'t': 1783360200, 'c': olderCycle},
          {'t': 1783360200, 'c': newerCycle},
        ],
        [
          {'t': 1783360200, 'c': newerCycle},
          {'t': 1783360200, 'c': olderCycle},
        ],
      ]) {
        expect(FrameTileApi.windFramesFromList(rows), [
          '1783360200@$newerCycle',
        ], reason: 'whatever order the API answers in');
      }
    });

    test('the timeline opens on the newer cycle, not the older one', () {
      // What the map does with these ids: an ascending sort by instant
      // (RasterTimelineLayer.frames), then nowFrameIndex scans from the end.
      final ids = FrameTileApi.windFramesFromList([
        {'t': 1783356600, 'c': olderCycle},
        {'t': 1783360200, 'c': olderCycle},
        {'t': 1783360200, 'c': newerCycle},
      ]);
      final frames = [
        for (final id in ids) MapFrame(id: id, time: parseFrameTime(id)),
      ]..sort((a, b) => a.time.compareTo(b.time));
      final now = DateTime.fromMillisecondsSinceEpoch(
        1783360200 * 1000 + 60000,
        isUtc: true,
      );

      expect(
        frames[nowFrameIndex(frames, now: now)].id,
        '1783360200@$newerCycle',
      );
      expect(
        frames.map((f) => f.time).toSet(),
        hasLength(frames.length),
        reason: 'one timeline step per valid time',
      );
    });

    test('rejects a row without either timestamp', () {
      expect(
        () => FrameTileApi.windFramesFromList([
          {'t': 1783360200},
        ]),
        throwsFormatException,
      );
    });

    test('rejects a wind id that cannot pin both time and cycle', () {
      expect(
        () => FrameTileApi.windFrameParts('1783360200'),
        throwsFormatException,
      );
    });
  });

  group('FrameTileApi channel-scoped list', () {
    late RegionSelection regions;

    setUp(() async {
      regions = RegionSelection(SettingsStore.inMemory({}));
    });

    test('each satellite channel hits its own list endpoint', () async {
      final adapter = _RecordingAdapter();
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final b13 = FrameTileApi(client, 'satellite', channel: '13');
      final b14 = FrameTileApi(client, 'satellite', channel: '14');

      await b13.getFrames();
      await b14.getFrames();

      expect(adapter.urls, hasLength(2));
      expect(adapter.urls[0], isNot(adapter.urls[1]));
      expect(adapter.urls[0], endsWith('/api/v2/tiles/satellite/13/list'));
      expect(adapter.urls[1], endsWith('/api/v2/tiles/satellite/14/list'));
    });

    test('raw and named channels occupy distinct paths', () async {
      final adapter = _RecordingAdapter();
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final b13 = FrameTileApi(client, 'satellite', channel: '13');
      final product = FrameTileApi(client, 'satellite', channel: 'btd_wvirw');

      await b13.getFrames();
      await product.getFrames();

      expect(adapter.urls, hasLength(2));
      expect(adapter.urls[0], isNot(adapter.urls[1]));
      expect(adapter.urls[0], contains('/satellite/13/list'));
      expect(adapter.urls[1], contains('/satellite/btd_wvirw/list'));
    });

    test('satellite tiles put channel and canonical style in the path', () {
      final adapter = _RecordingAdapter();
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final band = FrameTileApi(client, 'satellite', channel: '13');
      final product = FrameTileApi(
        client,
        'satellite',
        channel: 'btd_wvirw',
        style: 'bd',
      );

      expect(
        band.tileUrl('1783360200'),
        contains('/satellite/13/normal/1783360200/{z}/{x}/{y}.webp'),
      );
      band.style = 'jma';
      expect(
        band.tileUrl('1783360200'),
        contains('/satellite/13/jma/1783360200/{z}/{x}/{y}.webp'),
      );
      expect(
        product.tileUrl('1783360200'),
        contains('/satellite/btd_wvirw/normal/1783360200/{z}/{x}/{y}.webp'),
      );
    });

    test('each wind model hits its own list endpoint', () async {
      final adapter = _RecordingAdapter(
        body:
            '[{"t":1783360200,"c":1783339200},'
            '{"t":1783363800,"c":1783360800}]',
      );
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final gfs = FrameTileApi(client, 'wind', model: 'gfs');
      final ecmwf = FrameTileApi(client, 'wind', model: 'ecmwf');

      final frames = await gfs.getFrames();
      await ecmwf.getFrames();

      expect(frames, ['1783363800@1783360800', '1783360200@1783339200']);
      expect(adapter.urls, hasLength(2));
      expect(adapter.urls[0], isNot(adapter.urls[1]));
      expect(adapter.urls[0], endsWith('/api/v2/tiles/wind/gfs/list'));
      expect(adapter.urls[1], endsWith('/api/v2/tiles/wind/ecmwf/list'));
      // The tile URL template carries the model too, so MapLibre and the
      // warmer fetch the same field the list named.
      expect(
        gfs.tileUrl('1783360200@1783339200'),
        contains('/wind/gfs/1783339200/1783360200/{z}/{x}/{y}.webp'),
      );
      expect(
        ecmwf.tileUrl('1783360200@1783339200'),
        contains('/wind/ecmwf/1783339200/1783360200/{z}/{x}/{y}.webp'),
      );
    });

    test('a newer cycle gives the same valid time a different tile URL', () {
      final adapter = _RecordingAdapter();
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final gfs = FrameTileApi(client, 'wind', model: 'gfs');

      final old = gfs.tileUrl('1783360200@1783339200');
      final current = gfs.tileUrl('1783360200@1783360800');

      expect(old, isNot(current));
    });

    test('fetchWindBin targets the v1 binary endpoint per model', () async {
      final adapter = _RecordingAdapter();
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);
      final gfs = FrameTileApi(client, 'wind', model: 'gfs');

      await gfs.fetchWindBin('1783360200@1783339200');

      expect(adapter.urls, hasLength(1));
      expect(
        adapter.urls.single,
        contains('/api/v1/wind/gfs/1783339200/1783360200.bin'),
      );
    });
  });

  group('tier by path', () {
    test('radar and QPESUMS follow the selected core region', () async {
      final adapter = _RecordingAdapter();
      final regions = RegionSelection(SettingsStore.inMemory({}))
        ..core = CoreRegion.tyo1;
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);

      final radar = FrameTileApi(client, 'radar');
      await radar.getFrames();
      expect(
        adapter.urls.single,
        startsWith('https://api.core-tyo1.exptech.dev/'),
      );
      expect(
        radar.tileUrl('1783360200'),
        startsWith('https://static.core-tyo1.exptech.dev/'),
      );

      final qpesums = FrameTileApi(client, 'qpesums');
      expect(
        qpesums.tileUrl('1783360200'),
        startsWith('https://static.core-tyo1.exptech.dev/'),
      );
    });

    test('satellite and wind have no second region and stay on tnn1', () async {
      final adapter = _RecordingAdapter();
      final regions = RegionSelection(SettingsStore.inMemory({}))
        ..core = CoreRegion.tyo1;
      final client = ApiClient(Dio()..httpClientAdapter = adapter, regions);

      final satellite = FrameTileApi(client, 'satellite', channel: '13');
      await satellite.getFrames();
      expect(
        adapter.urls.single,
        startsWith('https://api.core-tnn1.exptech.dev/'),
      );
      expect(
        satellite.tileUrl('1783360200'),
        startsWith('https://static.core-tnn1.exptech.dev/'),
      );

      final wind = FrameTileApi(client, 'wind', model: 'gfs');
      expect(
        wind.tileUrl('1783360200@1783339200'),
        startsWith('https://static.core-tnn1.exptech.dev/'),
      );
    });

    test('a tile fails over exactly when its family has a second region', () {
      // The failover route is keyed off the URL, the tier off the path; this
      // pins the two together so a family moved between tiers moves both.
      final client = ApiClient(
        Dio(),
        RegionSelection(SettingsStore.inMemory({})),
      );
      expect(
        tileRoute(FrameTileApi(client, 'radar').tileUrl('1783360200'))?.tier,
        ApiTier.coreStatic,
      );
      expect(
        tileRoute(FrameTileApi(client, 'qpesums').tileUrl('1783360200'))?.tier,
        ApiTier.coreStatic,
      );
      expect(
        tileRoute(
          FrameTileApi(
            client,
            'satellite',
            channel: '13',
          ).tileUrl('1783360200'),
        ),
        isNull,
      );
      expect(
        tileRoute(
          FrameTileApi(
            client,
            'wind',
            model: 'gfs',
          ).tileUrl('1783360200@1783339200'),
        ),
        isNull,
      );
    });
  });
}
