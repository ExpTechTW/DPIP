import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seedlink/seedlink.dart';

const _shz = StreamId(
  network: 'ET',
  station: 'TNN1',
  location: '00',
  channel: 'SHZ',
);
const _shn = StreamId(
  network: 'ET',
  station: 'TNN1',
  location: '00',
  channel: 'SHN',
);
const _tato = StreamId(network: 'IU', station: 'TATO', channel: 'BHZ');

/// Long enough to never run out in a test that does not wait for it.
const _long = Duration(seconds: 20);
const _short = Duration(milliseconds: 40);
const _tick = Duration(milliseconds: 5);

final _since = DateTime.utc(2026, 12, 25, 14, 5, 9, 999);

/// 14:11:18.775 to 19.175 and from there to 19.575, both of [_shz].
final _records = () {
  final bytes = File('test/packages/seedlink/fixtures/tnn1_int32.mseed')
      .readAsBytesSync();
  return [
    Uint8List.sublistView(bytes, 0, 512),
    Uint8List.sublistView(bytes, 512),
  ];
}();

Uint8List _packet(List<int> record, {String header = 'SL00A0ff'}) =>
    Uint8List.fromList([...header.codeUnits, ...record]);

final _info = _packet(Uint8List(512), header: 'SLINFO  ');

/// The server's end of one connection, driven by the test.
final class _Peer {
  _Peer(this._socket) {
    _socket.setOption(SocketOption.tcpNoDelay, true);
    _socket.done.ignore();
  }

  final Socket _socket;
  late final _lines = StreamIterator(
    _socket.cast<List<int>>().transform(latin1.decoder).transform(_splitter),
  );
  static const _splitter = LineSplitter();

  /// The next command, or null when the client has closed the connection.
  Future<String?> line() async {
    try {
      return await _lines.moveNext() ? _lines.current : null;
    } on SocketException {
      return null; // A reset is also an end.
    }
  }

  /// Waits for the client to close the connection, whatever it sent before.
  Future<void> closed() async {
    while (await line() != null) {}
  }

  Future<void> send(List<int> bytes) {
    _socket.add(bytes);
    return _socket.flush();
  }

  Future<void> reply(String line) => send('$line\r\n'.codeUnits);

  /// Says OK until END; returns what was asked before it.
  Future<List<String>> accept() async {
    final commands = <String>[];
    while (true) {
      final command = await line();
      if (command == null) fail('closed after $commands');
      if (command == 'END') return commands;
      commands.add(command);
      await reply('OK');
    }
  }

  void close() => _socket.destroy();
}

final class _Server {
  _Server(this._server) {
    _server.listen((socket) {
      connections++;
      _peers.add(_Peer(socket));
    });
  }

  static Future<_Server> start() async {
    final server = _Server(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(server._server.close);
    return server;
  }

  final ServerSocket _server;
  final _peers = StreamController<_Peer>();
  late final _next = StreamIterator(_peers.stream);
  int connections = 0;

  int get port => _server.port;

  Future<_Peer> next() async {
    await _next.moveNext();
    return _next.current;
  }

  SeedLinkClient client({
    Duration replyTimeout = _long,
    Duration idleTimeout = _long,
    Duration minBackoff = _tick,
    Duration maxBackoff = _short,
  }) => SeedLinkClient(
    host: '127.0.0.1',
    port: port,
    replyTimeout: replyTimeout,
    idleTimeout: idleTimeout,
    minBackoff: minBackoff,
    maxBackoff: maxBackoff,
  );
}

/// A subscription that keeps what it gets.
final class _Follow {
  _Follow(
    SeedLinkClient client, {
    List<StreamId> streams = const [_shz],
    DateTime Function(StreamId stream)? since,
  }) {
    _subscription = client
        .follow(streams, since: since ?? (_) => _since)
        .listen(_onEvent);
    addTearDown(cancel);
  }

  late final StreamSubscription<SeedLinkEvent> _subscription;
  final events = <SeedLinkEvent>[];
  final _changes = StreamController<void>.broadcast();

  void _onEvent(SeedLinkEvent event) {
    events.add(event);
    _changes.add(null);
  }

  void pause() => _subscription.pause();
  void resume() => _subscription.resume();
  Future<void> cancel() => _subscription.cancel();

  Iterable<MiniSeedRecord> get records =>
      events.whereType<SeedLinkData>().map((e) => e.record);
  Iterable<SeedLinkDisconnected> get drops =>
      events.whereType<SeedLinkDisconnected>();

  Future<void> until(bool Function() test) async {
    while (!test()) {
      await _changes.stream.first.timeout(const Duration(seconds: 10));
    }
  }

  Future<void> untilRecords(int count) => until(() => records.length >= count);

  Future<SeedLinkDisconnected> drop([int number = 1]) async {
    await until(() => drops.length >= number);
    return drops.elementAt(number - 1);
  }
}

void main() {
  group('handshake:', () {
    test('one STATION with its SELECTs and a TIME per station', () async {
      final server = await _Server.start();
      final follow = _Follow(
        server.client(),
        streams: const [_shz, _tato, _shn, _shz],
      );
      final peer = await server.next();
      expect(await peer.accept(), [
        'STATION TNN1 ET',
        'SELECT 00SHZ.D',
        'SELECT 00SHN.D',
        'TIME 2026,12,25,14,05,09',
        'STATION TATO IU',
        'SELECT --BHZ.D',
        'TIME 2026,12,25,14,05,09',
      ]);
      await follow.until(() => follow.events.length == 2);
      expect(follow.events, [
        isA<SeedLinkConnecting>(),
        isA<SeedLinkConnected>(),
      ]);
    });

    test('is sent whole, without waiting for an answer in between', () async {
      final server = await _Server.start();
      final follow = _Follow(server.client(), streams: const [_shz, _tato]);
      final peer = await server.next();
      final commands = [for (var i = 0; i < 7; i++) await peer.line()];
      expect(commands.last, 'END');

      // Up only once the last command is answered.
      for (var i = 0; i < 5; i++) {
        await peer.reply('OK');
      }
      await Future<void>.delayed(_short);
      expect(follow.events, hasLength(1));
      await peer.send([...'OK\r\n'.codeUnits, ..._packet(_records.first)]);
      await follow.untilRecords(1);
      expect(follow.events[1], isA<SeedLinkConnected>());
    });

    test('each stream is asked for from its own time', () async {
      final server = await _Server.start();
      _Follow(
        server.client(),
        streams: const [_shz, _tato],
        since: (stream) =>
            stream == _tato ? _since.add(const Duration(minutes: 1)) : _since,
      );
      final commands = await (await server.next()).accept();
      expect(commands.where((c) => c.startsWith('TIME')), [
        'TIME 2026,12,25,14,05,09',
        'TIME 2026,12,25,14,06,09',
      ]);
    });

    test('a local time is sent as UTC', () async {
      final server = await _Server.start();
      _Follow(server.client(), since: (_) => _since.toLocal());
      final peer = await server.next();
      expect((await peer.accept()).last, 'TIME 2026,12,25,14,05,09');
    });

    test('nothing to follow is an error, not every station', () {
      expect(
        () =>
            const SeedLinkClient(host: '127.0.0.1')
                .follow(const [], since: (_) => _since),
        throwsArgumentError,
      );
    });

    test('replies and packets can be cut and joined anywhere', () async {
      final server = await _Server.start();
      final follow = _Follow(server.client());
      final peer = await server.next();
      for (var command = 0; command < 3; command++) {
        await peer.line();
        for (final part in ['O', 'K\r', '\n']) {
          await peer.send(part.codeUnits);
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      }
      expect(await peer.line(), 'END');
      final sent = [
        for (var i = 0; i < 6; i++) ...[
          ..._packet(_records[i % 2]),
          if (i == 2) ..._info,
        ],
      ];
      final random = Random(1);
      for (var at = 0; at < sent.length;) {
        final size = const [1, 3, 9, 200, 519, 521, 1100][random.nextInt(7)];
        final end = min(at + size, sent.length);
        await peer.send(sent.sublist(at, end));
        await Future<void>.delayed(const Duration(milliseconds: 1));
        at = end;
      }
      await follow.untilRecords(6);
      expect(follow.records.map((r) => r.samples.first), [
        for (var i = 0; i < 3; i++) ...[202532, 288538],
      ]);
      expect(follow.drops, isEmpty);
    });
  });

  test('a long backlog arrives whole and in order', () async {
    final server = await _Server.start();
    final follow = _Follow(server.client());
    final peer = await server.next();
    await peer.accept();
    final backlog = BytesBuilder();
    for (var i = 0; i < 3000; i++) {
      final record = Uint8List.fromList(_records.first);
      ByteData.sublistView(record).setInt32(64, i);
      backlog.add(_packet(record));
    }
    await peer.send(backlog.takeBytes());
    await follow.untilRecords(3000);
    expect(follow.records.map((r) => r.samples.first), [
      for (var i = 0; i < 3000; i++) i,
    ]);
  });

  test('a record that cannot be decoded is passed over', () async {
    final server = await _Server.start();
    final follow = _Follow(server.client());
    final peer = await server.next();
    await peer.accept();
    await peer.send([
      ..._packet(_records[0]),
      ..._packet(Uint8List(512)),
      ..._packet(_records[1]),
    ]);
    await follow.untilRecords(2);
    expect(follow.events, hasLength(4));
  });

  group('a connection that ends is reported and tried again:', () {
    Future<void> expectFailure(
      SeedLinkFailure failure,
      Future<void> Function(_Peer peer) script, {
      Duration replyTimeout = _long,
      Duration idleTimeout = _long,
    }) async {
      final server = await _Server.start();
      final follow = _Follow(
        server.client(replyTimeout: replyTimeout, idleTimeout: idleTimeout),
      );
      final peer = await server.next();
      await script(peer);
      expect((await follow.drop()).failure, failure);
      await peer.closed();
      await (await server.next()).accept();
      await follow.until(() => follow.events.last is SeedLinkConnected);
    }

    test('ERROR is refused', () async {
      await expectFailure(SeedLinkFailure.refused, (peer) async {
        await peer.line();
        await peer.reply('ERROR');
      });
    });

    test('closing during the handshake is refused', () async {
      await expectFailure(SeedLinkFailure.refused, (peer) async {
        peer.close();
      });
    });

    test('another kind of server is a protocol failure', () async {
      await expectFailure(SeedLinkFailure.protocol, (peer) async {
        await peer.line();
        await peer.reply('HTTP/1.1 400 Bad Request');
      });
      await expectFailure(SeedLinkFailure.protocol, (peer) async {
        await peer.line();
        await peer.send(Uint8List(300));
      });
    });

    test('no reply to a command is dropped', () async {
      await expectFailure(
        replyTimeout: _short * 5,
        SeedLinkFailure.dropped,
        (peer) => peer.line(),
      );
    });

    test('closing while streaming is dropped', () async {
      await expectFailure(SeedLinkFailure.dropped, (peer) async {
        await peer.accept();
        await peer.send('END'.codeUnits);
        peer.close();
      });
    });

    test('a packet that is not SeedLink is a protocol failure', () async {
      for (final header in ['SX000001', 'SL00001G', 'ERROR\r\n.']) {
        await expectFailure(SeedLinkFailure.protocol, (peer) async {
          await peer.accept();
          await peer.send(_packet(_records[0], header: header));
        });
      }
    });

    test('silence after a keepalive is dropped', () async {
      await expectFailure(
        replyTimeout: _short * 5,
        idleTimeout: _short,
        SeedLinkFailure.dropped,
        (peer) async {
          await peer.accept();
          expect(await peer.line(), 'INFO ID');
        },
      );
    });

    test('nothing listening is unreachable', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      await server.close();
      final follow = _Follow(
        SeedLinkClient(
          host: '127.0.0.1',
          port: port,
          minBackoff: _tick,
          maxBackoff: _tick,
        ),
      );
      expect((await follow.drop(2)).failure, SeedLinkFailure.unreachable);
    });
  });

  group('a station without data stays connected', () {
    test('as long as the keepalive is answered', () async {
      final server = await _Server.start();
      final follow = _Follow(server.client(idleTimeout: _short));
      final peer = await server.next();
      await peer.accept();
      for (var i = 0; i < 4; i++) {
        expect(await peer.line(), 'INFO ID');
        // Any byte is an answer; the rest of the packet can take its time.
        await peer.send(Uint8List.sublistView(_info, 0, 100));
        expect(await peer.line(), 'INFO ID');
        await peer.send(Uint8List.sublistView(_info, 100));
      }
      await peer.send(_packet(_records[0]));
      await follow.untilRecords(1);
      expect(follow.events, hasLength(3));
      expect(server.connections, 1);
    });

    test('while the subscription is paused', () async {
      final server = await _Server.start();
      final follow = _Follow(
        server.client(idleTimeout: _short, replyTimeout: _short * 5),
      );
      final peer = await server.next();
      await peer.accept();
      await follow.until(() => follow.events.length == 2);
      follow.pause();
      await peer.send(_packet(_records[0]));
      for (var i = 0; i < 8; i++) {
        expect(await peer.line(), 'INFO ID');
        await peer.send(_info);
      }
      expect(follow.events, hasLength(2));
      follow.resume();
      await follow.untilRecords(1);
      expect(follow.drops, isEmpty);
    });
  });

  group('resuming:', () {
    /// The `TIME` commands of the second attempt, after both records.
    Future<List<String>> secondAttempt({
      List<StreamId> streams = const [_shz],
      required DateTime since,
      List<Uint8List>? records,
      bool refuse = false,
    }) async {
      final server = await _Server.start();
      late final _Follow follow;
      follow = _Follow(
        server.client(),
        streams: streams,
        since: (_) => follow.events.whereType<SeedLinkConnecting>().length == 1
            ? _since
            : since,
      );
      var peer = await server.next();
      await peer.accept();
      final sent = records ?? _records;
      await peer.send([for (final record in sent) ..._packet(record)]);
      await follow.untilRecords(sent.length);
      peer.close();
      peer = await server.next();
      if (refuse) {
        await peer.line();
        await peer.reply('ERROR');
        peer = await server.next();
      }
      final commands = await peer.accept();
      return commands.where((c) => c.startsWith('TIME')).toList();
    }

    test('from the end of the data, rounded down', () async {
      expect(await secondAttempt(since: _since), ['TIME 2026,12,25,14,11,19']);
    });

    test('not from before what the caller still wants', () async {
      expect(await secondAttempt(since: DateTime.utc(2026, 12, 25, 15)), [
        'TIME 2026,12,25,15,00,00',
      ]);
    });

    test('from the stream that is furthest behind', () async {
      final late = Uint8List.fromList(_records[0])
        ..setAll(15, 'SHN'.codeUnits)
        ..[26] = 10; // 14:11:10.775
      expect(
        await secondAttempt(
          streams: const [_shz, _shn],
          since: _since,
          records: [..._records, late],
        ),
        ['TIME 2026,12,25,14,11,11'],
      );
    });

    test('from the start when a stream has sent nothing', () async {
      expect(await secondAttempt(streams: const [_shz, _shn], since: _since), [
        'TIME 2026,12,25,14,05,09',
      ]);
    });

    test(
      'from the start after an ERROR, which may be about the time',
      () async {
        expect(await secondAttempt(since: _since, refuse: true), [
          'TIME 2026,12,25,14,05,09',
        ]);
      },
    );
  });

  group('the wait between attempts', () {
    void expectAbout(Duration wait, int milliseconds) => expect(
      wait.inMicroseconds,
      inInclusiveRange(milliseconds * 750, milliseconds * 1250),
    );

    /// Lets every connection send a record and end after [uptime].
    Future<List<Duration>> waits(int count, {Duration? uptime}) async {
      final server = await _Server.start();
      final follow = _Follow(server.client(maxBackoff: _tick * 4));
      for (var i = 0; i < count; i++) {
        final peer = await server.next();
        if (uptime != null) {
          await peer.accept();
          await peer.send(_packet(_records[0]));
          await Future<void>.delayed(uptime);
        }
        peer.close();
        await follow.drop(i + 1);
      }
      return follow.drops.map((d) => d.retryIn).toList();
    }

    test('doubles up to the longest', () async {
      final [a, b, c, d] = await waits(4);
      expectAbout(a, 5);
      expectAbout(b, 10);
      expectAbout(c, 20);
      expectAbout(d, 20);
    });

    test('starts over after a connection with data', () async {
      for (final wait in await waits(3, uptime: _tick * 3)) {
        expectAbout(wait, 5);
      }
    });

    test('does not when the connection ended at once', () async {
      final server = await _Server.start();
      final follow = _Follow(
        server.client(
          minBackoff: const Duration(milliseconds: 200),
          maxBackoff: const Duration(milliseconds: 400),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final peer = await server.next();
        await peer.accept();
        await peer.send(_packet(_records[0]));
        await follow.untilRecords(i + 1);
        peer.close();
      }
      expectAbout((await follow.drop(2)).retryIn, 400);
    });
  });

  group('cancelling leaves nothing behind', () {
    /// Runs [body] and then checks that no timer it started is still active,
    /// no event followed its cancel and no attempt was made after it.
    Future<void> check(
      Future<_Follow> Function(_Server server) body, {
      required int connections,
    }) async {
      final server = await _Server.start();
      final timers = <Timer>[];
      final follow = await runZoned(
        () => body(server),
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            final timer = parent.createTimer(zone, duration, callback);
            timers.add(timer);
            return timer;
          },
        ),
      );
      final events = follow.events.length;
      expect(timers, isNotEmpty);
      expect(timers.where((t) => t.isActive), isEmpty);
      await Future<void>.delayed(_tick * 6);
      expect(follow.events, hasLength(events));
      expect(timers.where((t) => t.isActive), isEmpty);
      expect(server.connections, lessThanOrEqualTo(connections));
      for (var i = 0; i < server.connections; i++) {
        final peer = await server.next();
        while (await peer.line() != null) {}
      }
    }

    test('before the connect has started', () async {
      await check(connections: 1, (server) async {
        final follow = _Follow(server.client());
        await follow.cancel();
        return follow;
      });
    });

    test('while connecting', () async {
      await check(connections: 1, (server) async {
        final follow = _Follow(server.client());
        await follow.until(() => follow.events.isNotEmpty);
        await follow.cancel();
        return follow;
      });
    });

    test('while a command waits for its reply', () async {
      await check(connections: 1, (server) async {
        final follow = _Follow(server.client());
        while (server.connections == 0) {
          await Future<void>.delayed(Duration.zero);
        }
        await Future<void>.delayed(_tick);
        await follow.cancel();
        return follow;
      });
    });

    test('while streaming', () async {
      final server = await _Server.start();
      final follow = _Follow(server.client(idleTimeout: _short));
      final peer = await server.next();
      await peer.accept();
      await peer.send(_packet(_records[0]));
      await follow.untilRecords(1);
      await follow.cancel();
      expect(await peer.line(), isNull);
      await Future<void>.delayed(_short * 2);
      expect(follow.events, hasLength(3));
      expect(server.connections, 1);
    });

    test('while waiting for the next attempt', () async {
      final refused = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = refused.port;
      await refused.close();
      await check(connections: 0, (server) async {
        final follow = _Follow(
          SeedLinkClient(host: '127.0.0.1', port: port, minBackoff: _short),
        );
        await follow.drop();
        await follow.cancel();
        return follow;
      });
    });
  });

  group('a connect that hangs', () {
    late int cancelled;
    late Completer<Socket> connect;
    setUp(() {
      cancelled = 0;
      connect = Completer();
    });

    Future<T> withHangingConnect<T>(Future<T> Function() body) =>
        IOOverrides.runZoned(
          body,
          socketStartConnect: (host, port, {sourceAddress, sourcePort = 0}) =>
              Future.value(
                ConnectionTask.fromSocket(connect.future, () => cancelled++),
              ),
        );

    test('is given up in time, and unreachable', () async {
      await withHangingConnect(() async {
        final follow = _Follow(
          const SeedLinkClient(
            host: 'nowhere',
            connectTimeout: _short,
            minBackoff: _long,
          ),
        );
        expect((await follow.drop()).failure, SeedLinkFailure.unreachable);
        expect(cancelled, 1);
      });
    });

    test('is cancelled, and closed if it succeeds after all', () async {
      final server = await _Server.start();
      final socket = await Socket.connect('127.0.0.1', server.port);
      final peer = await server.next();
      await withHangingConnect(() async {
        final follow = _Follow(const SeedLinkClient(host: 'nowhere'));
        await follow.until(() => follow.events.isNotEmpty);
        await pumpEventQueue();
        await follow.cancel();
        expect(cancelled, 1);
        connect.complete(socket);
        expect(await peer.line(), isNull);
        expect(follow.events, hasLength(1));
      });
    });
  });
}
