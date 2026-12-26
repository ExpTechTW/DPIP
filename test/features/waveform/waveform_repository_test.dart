/// Station waveform data layer: the FDSN channel table and the stream's events.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/dio_client.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/waveform/data/waveform_repository_impl.dart';
import 'package:dpip/features/waveform/data/waveform_station_api.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

const _header =
    '#Network|Station|Location|Channel|Latitude|Longitude|Elevation|Depth|'
    'Azimuth|Dip|SensorDescription|Scale|ScaleFreq|ScaleUnits|SampleRate|'
    'StartTime|EndTime';

/// What the server answered on 2026-12-26, less most of the stations far away.
const _table =
    '$_header\n'
    'ET|KHH1|00|SHZ|22.6593|120.3134|13|0|0|-90|LGT-4.5|24739011613.44|4.5|M/S|50|2026-12-25T14:31:07.659000|\n'
    'ET|TNN1|00|SHZ|22.9805|120.2928|20|0|0|-90|LGT-4.5C|85899345880|4.5|M/S|50|2026-12-25T14:31:06.807000|\n'
    'HK|HKPS||BHZ|22.277599|114.141502|196.3|0.0|0.0|-90.0|Streckeisen STS-2 G3/Quanterra 330HR Linear Phase|2.50877E9|0.2|M/S|40.0|2009-10-29T00:00:00.0000|\n'
    'HK|HKPS||HHZ|22.277599|114.141502|196.3|0.0|0.0|-90.0|Streckeisen STS-2 G3/Quanterra 330HR Linear Phase|2.51042E9|0.4|M/S|100.0|2009-10-29T00:00:00.0000|\n'
    'HK|HKPS|00|BHZ|22.277599|114.141502|196.3|0.0|0.0|-90.0|Streckeisen STS-2 G3/Quanterra 330HR Linear Phase|2.50877E9|0.2|M/S|20.0|2010-03-18T00:00:00.0000|\n'
    'IU|ANMO|00|BHZ|34.94591|-106.4572|1632.7|188.0|0.0|-90.0|Streckeisen STS-6A VBB Seismometer|1.98475E9|0.02|m/s|40.0|2018-07-09T20:45:00.0000|\n'
    'IU|TATO|00|BHZ|24.9735|121.4971|75.0|85.0|0.0|-90.0|Velocity Sensor|1.98475E9|0.02|m/s|40.0|2025-08-05T10:00:00.0000|\n'
    'IU|TATO|10|BHZ|24.9735|121.4971|147.0|13.0|0.0|-90.0|Velocity Sensor|1.97133E9|0.02|m/s|40.0|2025-08-06T11:00:00.0000|\n'
    'JP|JMZ||BHZ|25.81983|131.223663|50.0|0.0|0.0|-90.0|Streckeisen STS-2|1.0E9|8.0|M/S|20.0|1996-10-24T00:00:00.0000|\n'
    'JP|YOJ||BHZ|24.467199|123.011299|32.0|0.0|0.0|-90.0|Streckeisen STS-2|1.0E9|8.0|M/S|20.0|1996-10-14T00:00:00.0000|\n'
    'TW|YULB||BHZ|23.3925|121.297096|340.0|0.0|0.0|-90.0|Nanometrics Trillium 240 Sec Response/Quanterra 33|2.01304E9|0.1|M/S|20.0|2008-08-13T01:01:30.0000|\n';

const _towns = TownDirectory({
  '6400500': Town(
    code: '6400500',
    city: '高雄',
    town: '三民',
    lat: 22.65,
    lng: 120.31,
    cityLevel: '市',
    townLevel: '區',
  ),
});

void main() {
  group('station list', () {
    test('asks for the vertical velocity of the networks around', () async {
      final server = _Server(200, _table);
      final stations = (await server.repository.stations()).valueOrNull!;
      expect(server.asked.single.toString(), startsWith(_queryUrl));
      expect(server.asked.single.queryParameters, {
        'format': 'text',
        'level': 'channel',
        'network': 'ET,IU,TW,JP,PS,HK',
        'channel': 'HHZ,EHZ,SHZ,BHZ',
      });
      expect(stations, hasLength(6));
    });

    test('is what is around Taiwan, the quickest networks first, each by its '
        'fastest channel', () {
      final stations = WaveformRepositoryImpl.parseStations(_table, _towns);
      expect(stations.map((s) => '${s.id}'), [
        'ET.KHH1.00.SHZ',
        'ET.TNN1.00.SHZ',
        'IU.TATO.00.BHZ',
        'TW.YULB..BHZ',
        'JP.YOJ..BHZ',
        'HK.HKPS..HHZ',
      ]);
      expect(stations.first.key, 'ET.KHH1');
      expect(stations.first.latitude, 22.6593);
      expect(stations.first.longitude, 120.3134);
    });

    test('every network asked for has its operator named', () {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        for (final network in WaveformStationApi.networks) {
          expect(l10n.waveformOperator(network), isNot(network));
        }
      }
    });

    test('the scale becomes counts per µm/s, whatever the unit\'s case', () {
      final stations = WaveformRepositoryImpl.parseStations(_table, _towns);
      expect(stations.first.countsPerUnit, closeTo(24739.01161344, 1e-6));
      expect(stations[2].countsPerUnit, closeTo(1984.75, 1e-9));
    });

    test('only ExpTech\'s own are expected within seconds', () {
      final stations = WaveformRepositoryImpl.parseStations(_table, _towns);
      expect(stations.map((s) => s.liveLimit.inSeconds), [
        10,
        10,
        for (var i = 0; i < 4; i++) 120,
      ]);
    });

    test('has the city it stands in, and none outside Taiwan', () {
      final towns = TownDirectory.fromJson(
        jsonDecode(
          utf8.decode(
            gzip.decode(File('assets/location.json.Z').readAsBytesSync()),
          ),
        ) as Map<String, dynamic>,
      );
      expect(
        WaveformRepositoryImpl.parseStations(_table, towns).map((s) => s.city),
        ['高雄市', '臺南市', '新北市', '花蓮縣', null, null],
      );
      for (final (place, latitude, longitude) in [
        ('Yonaguni', 24.467199, 123.011299),
        ('Ishigaki', 24.3793, 124.2347),
        ('Miyakojima', 24.740801, 125.327797),
        ('Okinawa', 26.836, 128.272507),
        ('Hong Kong', 22.277599, 114.141502),
      ]) {
        expect(towns.nearest(latitude, longitude), isNull, reason: place);
      }
    });

    test('a line it cannot use is skipped, not the list', () {
      const good =
          'ET|GOOD|00|SHZ|23|120|0|0|0|-90|X|1e9|4.5|M/S|50|2026-12-25T00:00:00|';
      final stations = WaveformRepositoryImpl.parseStations(
        '$_header\n'
        'ET|SHORT|00|SHZ|23|120\n'
        'ET|NOLAT|00|SHZ||120|0|0|0|-90|X|1e9|4.5|M/S|50|2026-12-25T00:00:00|\n'
        'ET|NOSCALE|00|SHZ|23|120|0|0|0|-90|X||4.5|M/S|50|2026-12-25T00:00:00|\n'
        'ET|ZERO|00|SHZ|23|120|0|0|0|-90|X|0|4.5|M/S|50|2026-12-25T00:00:00|\n'
        'ET|GAL|00|SNZ|23|120|0|0|0|-90|X|1e3|1|M/S**2|50|2026-12-25T00:00:00|\n'
        'ET|EAST|00|SHE|23|120|0|0|90|0|X|1e9|4.5|M/S|50|2026-12-25T00:00:00|\n'
        'ET|SLOW|00|LHZ|23|120|0|0|0|-90|X|1e9|4.5|M/S|1|2026-12-25T00:00:00|\n'
        'ET|NORATE|00|SHZ|23|120|0|0|0|-90|X|1e9|4.5|M/S||2026-12-25T00:00:00|\n'
        'XX|OTHER|00|SHZ|23|120|0|0|0|-90|X|1e9|4.5|M/S|50|2026-12-25T00:00:00|\n'
        '$good\n',
        _towns,
      );
      expect(stations.map((s) => s.code), ['GOOD']);
    });

    test('a bodyless 204 is an empty list', () async {
      final result = await _Server(204, '').repository.stations();
      expect(result.isOk, isTrue);
      expect(result.valueOrNull, isEmpty);
    });

    test(
      'a failure and a page that is no table are errors, not empty',
      () async {
        expect(
          (await _Server(503, 'down').repository.stations()).failureOrNull,
          isA<NetworkFailure>(),
        );
        expect(
          (await _Server(
            200,
            '<html>Sign in to Wi-Fi</html>',
          ).repository.stations()).failureOrNull,
          isA<DecodeFailure>(),
        );
      },
    );
  });

  group('stream', () {
    const station = WaveformStation(
      id: StreamId(
        network: 'ET',
        station: 'TNN1',
        location: '00',
        channel: 'SHZ',
      ),
      city: '臺南市',
      latitude: 23,
      longitude: 120,
      countsPerUnit: 4,
      liveLimit: Duration(seconds: 10),
    );
    const other = WaveformStation(
      id: StreamId(network: 'IU', station: 'TATO', channel: 'BHZ'),
      city: '新北市',
      latitude: 25,
      longitude: 121.5,
      countsPerUnit: 1,
      liveLimit: Duration(minutes: 2),
    );

    test('follows each station\'s channel, each since its own time', () {
      final since = DateTime.utc(2026, 12, 25, 12);
      late List<StreamId> asked;
      late List<DateTime> askedSince;
      final repository = _Server(204, '').repositoryWith((
        streams, {
        required since,
      }) {
        asked = streams;
        askedSince = [for (final id in streams) since(id)];
        return const Stream.empty();
      });
      repository.follow([
        station,
        other,
      ], since: (s) => s == station ? since : since.add(_minute));
      expect(asked, [station.id, other.id]);
      expect(askedSince, [since, since.add(_minute)]);
    });

    test('events map across, samples in display units, no sample data in the '
        'log', () async {
      Log.talker.cleanHistory();
      final start = DateTime.utc(2026, 12, 25, 12);
      final repository = _Server(204, '').repositoryWith(
        (streams, {required since}) => Stream.fromIterable([
          const SeedLinkConnecting(),
          const SeedLinkConnected(),
          SeedLinkData(
            MiniSeedRecord(
              id: station.id,
              start: start,
              sampleRate: 50,
              encoding: SampleEncoding.steim2,
              samples: Float64List.fromList([8, -2, 12345]),
            ),
          ),
          // Not asked for, so nobody knows its scale.
          SeedLinkData(
            MiniSeedRecord(
              id: const StreamId(network: 'XX', station: 'A', channel: 'SHZ'),
              start: start,
              sampleRate: 50,
              encoding: SampleEncoding.steim2,
              samples: Float64List(3),
            ),
          ),
          const SeedLinkDisconnected(
            SeedLinkFailure.dropped,
            retryIn: Duration(seconds: 2),
          ),
        ]),
      );
      final events = await repository.follow([
        station,
        other,
      ], since: (_) => start).toList();

      expect(events, [
        isA<WaveformConnecting>(),
        isA<WaveformConnected>(),
        isA<WaveformSamples>(),
        isA<WaveformDisconnected>(),
      ]);
      final samples = events[2] as WaveformSamples;
      expect(samples.station, station);
      expect(samples.start, start);
      expect(samples.sampleRate, 50);
      expect(samples.values, [2, -0.5, 3086.25]);

      final logged = [
        for (final entry in Log.talker.history) entry.message ?? '',
      ];
      expect(logged, [
        'SeedLink: connected, 2 stations',
        'SeedLink: dropped, next attempt in 2 s',
      ]);
    });

    test('cancelling reaches the client', () async {
      var open = 0;
      final repository = _Server(204, '').repositoryWith((
        streams, {
        required since,
      }) {
        final source = StreamController<SeedLinkEvent>(
          onListen: () => open++,
          onCancel: () => open--,
        );
        return source.stream;
      });
      final subscription = repository
          .follow([station], since: (_) => DateTime.utc(2026))
          .listen((_) {});
      expect(open, 1);
      await subscription.cancel();
      expect(open, 0);
    });
  });
}

const _minute = Duration(minutes: 1);

const _queryUrl = 'https://fdsn.exptech.dev/fdsnws/station/1/query?';

/// The app's own Dio, answered by a canned status and body.
final class _Server implements HttpClientAdapter {
  _Server(this.status, this.body);

  final int status;
  final String body;
  final asked = <Uri>[];

  WaveformRepositoryImpl get repository =>
      repositoryWith((streams, {required since}) => const Stream.empty());

  WaveformRepositoryImpl repositoryWith(SeedLinkFollow follow) =>
      WaveformRepositoryImpl(
        WaveformStationApi(
          ApiClient(
            createDio()..httpClientAdapter = this,
            RegionSelection(SettingsStore.inMemory()),
          ),
        ),
        _towns,
        follow: follow,
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.uri);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        if (body.isNotEmpty)
          Headers.contentTypeHeader: ['text/plain; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
