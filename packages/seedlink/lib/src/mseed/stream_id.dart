/// One channel of one station, by its SEED codes.
final class StreamId {
  const StreamId({
    required this.network,
    required this.station,
    this.location = '',
    required this.channel,
  });

  /// Up to two characters, e.g. `ET`.
  final String network;

  /// Up to five characters, e.g. `TNN1`.
  final String station;

  /// Two characters or empty, e.g. `00`.
  final String location;

  /// Three characters: band, instrument, orientation — e.g. `SHZ`.
  final String channel;

  @override
  bool operator ==(Object other) =>
      other is StreamId &&
      other.network == network &&
      other.station == station &&
      other.location == location &&
      other.channel == channel;

  @override
  int get hashCode => Object.hash(network, station, location, channel);

  /// `NET.STA.LOC.CHA`, with an empty location kept: `IU.TATO..BHZ`.
  @override
  String toString() => '$network.$station.$location.$channel';
}
