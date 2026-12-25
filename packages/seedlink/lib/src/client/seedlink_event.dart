import 'package:seedlink/src/mseed/mini_seed_record.dart';

/// Why a connection ended.
enum SeedLinkFailure {
  /// The host could not be reached, or did not answer the connect in time.
  unreachable,

  /// The server answered and said no: an `ERROR` reply, or it closed the
  /// connection before the handshake was done (a full server does this).
  refused,

  /// The connection was up and ended, or went silent past a keepalive.
  dropped,

  /// The server sent bytes that are not SeedLink v3.
  protocol,
}

/// What `SeedLinkClient.follow` reports, in order.
sealed class SeedLinkEvent {
  const SeedLinkEvent();
}

/// A connection attempt is starting.
final class SeedLinkConnecting extends SeedLinkEvent {
  const SeedLinkConnecting();
}

/// The handshake is done; records follow as the server has them. A station
/// that is not sending data stays here without a record.
final class SeedLinkConnected extends SeedLinkEvent {
  const SeedLinkConnected();
}

/// One decoded record.
final class SeedLinkData extends SeedLinkEvent {
  const SeedLinkData(this.record);

  final MiniSeedRecord record;
}

/// The connection ended. The next attempt starts by itself after [retryIn].
final class SeedLinkDisconnected extends SeedLinkEvent {
  const SeedLinkDisconnected(this.failure, {required this.retryIn});

  final SeedLinkFailure failure;
  final Duration retryIn;
}
