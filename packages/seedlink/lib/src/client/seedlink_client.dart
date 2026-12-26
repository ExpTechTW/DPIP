import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:seedlink/src/client/seedlink_event.dart';
import 'package:seedlink/src/mseed/mini_seed_record.dart';
import 'package:seedlink/src/mseed/stream_id.dart';

/// A SeedLink v3 client.
///
/// It holds nothing between calls: each [follow] owns one TCP connection from
/// listen to cancel.
final class SeedLinkClient {
  const SeedLinkClient({
    required this.host,
    this.port = 18000,
    this.connectTimeout = const Duration(seconds: 10),
    this.replyTimeout = const Duration(seconds: 10),
    this.idleTimeout = const Duration(seconds: 30),
    this.minBackoff = const Duration(seconds: 2),
    this.maxBackoff = const Duration(seconds: 60),
  });

  final String host;
  final int port;

  /// How long the TCP connect may take.
  final Duration connectTimeout;

  /// How long the server may take to answer the next command or a keepalive.
  final Duration replyTimeout;

  /// How long the connection may stay silent before a keepalive (`INFO ID`)
  /// checks it. A quiet station is not a dead connection.
  final Duration idleTimeout;

  /// The first and the longest wait between attempts, give or take a quarter.
  ///
  /// It doubles in between and starts over once a record has arrived — unless
  /// the connection ended within twice [minBackoff], so that a server which
  /// accepts, sends and hangs up every time is still left alone.
  final Duration minBackoff;
  final Duration maxBackoff;

  /// Follows [streams], starting with what the server still has since [since].
  ///
  /// A single-subscription stream: listening connects, cancelling closes the
  /// socket and stops the retries. It never ends or errors by itself — a lost
  /// connection is a [SeedLinkDisconnected] and a new attempt. Pausing the
  /// subscription only holds its events back; the connection stays up.
  ///
  /// [since] is asked for each stream again at every attempt, and an attempt
  /// after data of it has arrived resumes where that ended if that is later, so
  /// a reconnect fetches only what was missed and never more than the caller
  /// still wants.
  Stream<SeedLinkEvent> follow(
    List<StreamId> streams, {
    required DateTime Function(StreamId stream) since,
  }) {
    // Without a station the server would send every one it has.
    if (streams.isEmpty) throw ArgumentError.value(streams, 'streams', 'empty');
    return _Follower(this, streams, since).events;
  }
}

const _headerLength = 8;
const _packetLength = _headerLength + 512;

/// No reply to a command is anywhere near this long.
const _longestReply = 256;

/// One [SeedLinkClient.follow], from listen to cancel.
///
/// It runs in callbacks rather than in an `async` loop, so that a cancel takes
/// effect at once wherever the connection is.
final class _Follower {
  _Follower(this._client, List<StreamId> streams, this._since)
    : _backoff = _client.minBackoff {
    for (final id in streams.toSet()) {
      (_stations[(id.station, id.network)] ??= []).add(id);
    }
  }

  final SeedLinkClient _client;
  final DateTime Function(StreamId stream) _since;
  final _stations = <(String, String), List<StreamId>>{};

  late final _events = StreamController<SeedLinkEvent>(
    onListen: _connect,
    onCancel: _close,
  );

  Stream<SeedLinkEvent> get events => _events.stream;

  /// Goes up when an attempt ends, which is how a connect that was given up
  /// but succeeds after all is told from the current one.
  int _attempt = 0;
  ConnectionTask<Socket>? _connecting;
  Socket? _socket;
  StreamSubscription<Uint8List>? _input;

  /// What the current state is waiting for: the connect, a reply, data, or the
  /// next attempt. It is never two of them at once.
  Timer? _timer;

  /// How many commands the server has yet to answer; 0 once it is streaming.
  int _unanswered = 0;

  /// Received, but not yet a whole reply or packet.
  Uint8List _rest = Uint8List(0);

  /// Where the received data ends, by stream.
  final _ends = <StreamId, DateTime>{};

  Duration _backoff;
  bool _hasData = false;
  final _uptime = Stopwatch();

  Future<void> _connect() async {
    final attempt = _attempt;
    _events.add(const SeedLinkConnecting());
    _wait(_client.connectTimeout, () => _fail(SeedLinkFailure.unreachable));
    try {
      final task = await Socket.startConnect(_client.host, _client.port);
      if (attempt == _attempt) {
        _connecting = task;
      } else {
        task.cancel();
      }
      final socket = await task.socket;
      if (attempt == _attempt) {
        _greet(socket);
      } else {
        socket.destroy();
      }
    } on Exception {
      if (attempt == _attempt) _fail(SeedLinkFailure.unreachable);
    }
  }

  void _greet(Socket socket) {
    _connecting = null;
    _socket = socket;
    // A failed write also ends the input, which is where it is dealt with.
    socket.done.ignore();
    _input = socket.listen(
      _onBytes,
      onError: (Object _) => _onEnd(),
      onDone: _onEnd,
      cancelOnError: true,
    );
    _uptime
      ..reset()
      ..start();
    // All of it at once: with a round trip for each command, twenty stations
    // would take seconds. The server answers in order, and `END` not at all.
    final commands = _handshake().toList();
    _unanswered = commands.length;
    _send([...commands, 'END'].join('\r\n'));
    _awaitReply();
  }

  /// Every command that is answered. No `HELLO`: it only asks for the server's
  /// name.
  Iterable<String> _handshake() sync* {
    for (final MapEntry(key: (station, network), value: streams)
        in _stations.entries) {
      yield 'STATION $station $network';
      for (final id in streams) {
        yield 'SELECT ${id.location.padRight(2, '-')}${id.channel}.D';
      }
      yield 'TIME ${_seedTime(_resumeAt(streams))}';
    }
  }

  /// Where the one of [streams] that is furthest behind has to go on: at the end
  /// of its data already here, and never before what is wanted of it.
  DateTime _resumeAt(List<StreamId> streams) => streams
      .map((id) {
        final since = _since(id).toUtc();
        final end = _ends[id];
        return end != null && end.isAfter(since) ? end : since;
      })
      .reduce((a, b) => a.isBefore(b) ? a : b);

  void _awaitReply() =>
      _wait(_client.replyTimeout, () => _fail(SeedLinkFailure.dropped));

  void _send(String command) => _socket!.add('$command\r\n'.codeUnits);

  void _awaitData() => _wait(_client.idleTimeout, () {
    _send('INFO ID');
    _awaitReply();
  });

  void _onBytes(Uint8List chunk) {
    if (_unanswered == 0) _awaitData();
    // What is left over is less than a packet, so this copies each byte about
    // once however much arrives together.
    final bytes = _rest.isEmpty
        ? chunk
        : (BytesBuilder(copy: false)
                ..add(_rest)
                ..add(chunk))
              .takeBytes();
    var at = 0;
    while (true) {
      final taken = _unanswered == 0
          ? _takePacket(bytes, at)
          : _takeReply(bytes, at);
      if (_socket == null) return;
      if (taken == 0) break;
      at += taken;
    }
    _rest = Uint8List.sublistView(bytes, at);
  }

  /// Handles the reply at [at] and returns its length, 0 if it is incomplete.
  int _takeReply(Uint8List bytes, int at) {
    final end = bytes.indexOf(0x0a, at);
    if (end < 0) {
      if (bytes.length - at > _longestReply) _fail(SeedLinkFailure.protocol);
      return 0;
    }
    final reply = String.fromCharCodes(bytes, at, end).trim();
    if (reply == 'OK') {
      if (--_unanswered > 0) {
        _awaitReply();
      } else {
        _events.add(const SeedLinkConnected());
        _awaitData();
      }
    } else if (reply.startsWith('ERROR')) {
      // It may be the time that it refuses. One record from a station with a
      // wrong clock would then keep every attempt from succeeding.
      _ends.clear();
      _fail(SeedLinkFailure.refused);
    } else {
      _fail(SeedLinkFailure.protocol);
    }
    return end + 1 - at;
  }

  /// Handles the packet at [at] and returns its length, 0 if it is incomplete.
  int _takePacket(Uint8List bytes, int at) {
    if (bytes.length - at < _headerLength) return 0;
    final header = String.fromCharCodes(bytes, at, at + _headerLength);
    final isInfo = header.startsWith('SLINFO');
    if (!isInfo && !_dataHeader.hasMatch(header)) {
      _fail(SeedLinkFailure.protocol);
      return 0;
    }
    if (bytes.length - at < _packetLength) return 0;
    if (!isInfo) {
      _onRecord(
        Uint8List.sublistView(bytes, at + _headerLength, at + _packetLength),
      );
    }
    return _packetLength;
  }

  static final _dataHeader = RegExp(r'^SL[0-9A-Fa-f]{6}$');

  void _onRecord(Uint8List bytes) {
    final MiniSeedRecord record;
    try {
      record = MiniSeedRecord.parse(bytes);
    } on FormatException {
      return; // Packets have a fixed length, so the next one is not affected.
    }
    _hasData = true;
    final end = record.end;
    final known = _ends[record.id];
    if (known == null || end.isAfter(known)) _ends[record.id] = end;
    _events.add(SeedLinkData(record));
  }

  /// The server closed the connection, or it broke.
  void _onEnd() => _fail(
    _unanswered == 0 ? SeedLinkFailure.dropped : SeedLinkFailure.refused,
  );

  void _fail(SeedLinkFailure failure) {
    if (_hasData && _uptime.elapsed >= _client.minBackoff * 2) {
      _backoff = _client.minBackoff;
    }
    _close();
    final retryIn = _backoff * (0.75 + math.Random().nextDouble() / 2);
    _backoff *= 2;
    if (_backoff > _client.maxBackoff) _backoff = _client.maxBackoff;
    _events.add(SeedLinkDisconnected(failure, retryIn: retryIn));
    _wait(retryIn, _connect);
  }

  /// Leaves nothing of the current attempt, nor the wait for the next one.
  void _close() {
    _attempt++;
    _timer?.cancel();
    _connecting?.cancel();
    _connecting = null;
    _input?.cancel();
    _input = null;
    _socket?.destroy();
    _socket = null;
    _rest = Uint8List(0);
    _hasData = false;
  }

  void _wait(Duration duration, void Function() then) {
    _timer?.cancel();
    _timer = Timer(duration, then);
  }
}

/// [time] as SeedLink writes it. It has whole seconds, so this rounds down.
String _seedTime(DateTime time) => [
  time.year,
  time.month,
  time.day,
  time.hour,
  time.minute,
  time.second,
].map((part) => '$part'.padLeft(2, '0')).join(',');
