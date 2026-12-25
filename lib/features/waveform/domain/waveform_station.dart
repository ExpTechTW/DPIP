/// A seismic station that can be followed live.
library;

import 'package:seedlink/seedlink.dart' show StreamId;

/// One station, by the channel of it the app shows: vertical ground velocity.
final class WaveformStation {
  const WaveformStation({
    required this.id,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.countsPerUnit,
    required this.liveLimit,
  });

  /// The channel's name on the stream.
  final StreamId id;

  /// The Taiwanese city it stands in, or null for a station elsewhere.
  final String? city;

  final double latitude;
  final double longitude;

  /// Digitiser counts per µm/s.
  final double countsPerUnit;

  /// How old the newest sample may be while the station is sending as usual.
  final Duration liveLimit;

  String get code => id.station;

  /// Tells it from every other station, whichever channel of it is shown.
  String get key => '${id.network}.${id.station}';
}
