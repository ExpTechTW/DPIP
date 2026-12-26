/// [WaveformRepository] over the FDSN station service and SeedLink.
library;

import 'dart:typed_data';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_exception.dart';
import 'package:dpip/features/waveform/data/waveform_station_api.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:seedlink/seedlink.dart';

/// `SeedLinkClient.follow`, as a function so a test can stand in for the
/// socket.
typedef SeedLinkFollow = Stream<SeedLinkEvent> Function(
  List<StreamId> streams, {
  required DateTime Function(StreamId stream) since,
});

class WaveformRepositoryImpl implements WaveformRepository {
  const WaveformRepositoryImpl(this._api, this._towns, {required this._follow});

  final WaveformStationApi _api;
  final TownDirectory _towns;
  final SeedLinkFollow _follow;

  @override
  Future<Result<List<WaveformStation>>> stations() =>
      guardResult(() async => parseStations(await _api.getChannels(), _towns));

  /// The part of the map the layer is about: Taiwan, and as far as Okinawa and
  /// Hong Kong.
  static bool _isNearby(double latitude, double longitude) =>
      latitude >= 20 && latitude <= 28 && longitude >= 113 && longitude <= 129;

  /// Twice the highest frequency the layer shows.
  static const double _minSampleRate = 20;

  /// ExpTech's own stations are a second behind. The others arrive through
  /// their networks' public servers in records of up to twenty seconds, and
  /// those of the Broadband Array in Taiwan a steady minute late on top.
  static Duration _liveLimitOf(String network) => network == 'ET'
      ? const Duration(seconds: 10)
      : const Duration(minutes: 2);

  /// The nearby stations in an FDSN channel table, each by its fastest vertical
  /// velocity channel, in the order of [WaveformStationApi.networks].
  ///
  /// A line that is malformed or of another kind of channel is skipped: one odd
  /// channel must not hide the other stations. A body that is not such a table
  /// at all (a captive portal's page) throws, or it would read as "no stations".
  static List<WaveformStation> parseStations(String body, TownDirectory towns) {
    if (body.isEmpty) return const [];
    if (!body.startsWith('#')) {
      throw const FormatException('Not an FDSN text table');
    }
    final fastest = <String, (double, WaveformStation)>{};
    for (final line in body.split('\n').skip(1)) {
      final fields = line.split('|');
      if (fields.length < 15) continue;
      final [network, code, location, channel, ...] = fields;
      final latitude = double.tryParse(fields[4]);
      final longitude = double.tryParse(fields[5]);
      final countsPerMetre = double.tryParse(fields[11]);
      final sampleRate = double.tryParse(fields[14]);
      if (!WaveformStationApi.networks.contains(network) ||
          code.isEmpty ||
          !channel.endsWith('Z') ||
          fields[13].toUpperCase() != 'M/S' ||
          latitude == null ||
          longitude == null ||
          !_isNearby(latitude, longitude) ||
          countsPerMetre == null ||
          !countsPerMetre.isFinite ||
          countsPerMetre == 0 ||
          sampleRate == null ||
          sampleRate < _minSampleRate) {
        continue;
      }
      final station = WaveformStation(
        id: StreamId(
          network: network,
          station: code,
          location: location,
          channel: channel,
        ),
        city: towns.nearest(latitude, longitude)?.cityName,
        latitude: latitude,
        longitude: longitude,
        countsPerUnit: countsPerMetre / 1e6,
        liveLimit: _liveLimitOf(network),
      );
      final known = fastest[station.key];
      if (known == null || known.$1 < sampleRate) {
        fastest[station.key] = (sampleRate, station);
      }
    }
    return [
      for (final network in WaveformStationApi.networks)
        for (final (_, station) in fastest.values)
          if (station.id.network == network) station,
    ];
  }

  @override
  Stream<WaveformEvent> follow(
    List<WaveformStation> stations, {
    required DateTime Function(WaveformStation station) since,
  }) {
    final byId = {for (final station in stations) station.id: station};
    // Not an `async*`: that would close the connection only once something
    // more had arrived on it.
    return _follow([...byId.keys], since: (id) => since(byId[id]!)).expand((
      event,
    ) sync* {
      switch (event) {
        case SeedLinkConnecting():
          yield const WaveformConnecting();
        case SeedLinkConnected():
          Log.info('SeedLink: connected, ${byId.length} stations');
          yield const WaveformConnected();
        case SeedLinkDisconnected(:final failure, :final retryIn):
          Log.warning(
            'SeedLink: ${failure.name}, '
            'next attempt in ${retryIn.inSeconds} s',
          );
          yield const WaveformDisconnected();
        case SeedLinkData(:final record):
          // The server only sends what it was asked for; what is not of a
          // station known here could not be scaled.
          final station = byId[record.id];
          if (station == null) return;
          final samples = record.samples;
          final values = Float64List(samples.length);
          for (var i = 0; i < values.length; i++) {
            values[i] = samples[i] / station.countsPerUnit;
          }
          yield WaveformSamples(
            station: station,
            start: record.start,
            sampleRate: record.sampleRate,
            values: values,
          );
      }
    });
  }
}
