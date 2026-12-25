/// Follows one station and holds what its plots draw.
library;

import 'dart:async';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/realtime/elapsed.dart';
import 'package:dpip/core/realtime/realtime_state.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:dpip/features/waveform/domain/waveform_station.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:seedlink/seedlink.dart';

/// Drives the spectrogram layer: its dots on the map and its sheet.
///
/// Listeners run when [stations], the station or [status] changes, and when an
/// empty [trace] gets its first samples. The rest arrive several times a second
/// and only go into [trace]; the plots repaint on [ticks], once a second,
/// whatever the station's rate.
///
/// The public relay takes 300 connections in total, 4 per address, and 20 new
/// ones a minute per address — which a whole household or a mobile carrier's
/// NAT may share. So a connection is rationed: [start] and [stop] tie it to the
/// sheet being on screen, there is never a second one, the last is closed before
/// the next is opened, and [_connectDelay] keeps quick taps from opening one
/// each. This must not become an always-on feed.
final class WaveformController extends ChangeNotifier {
  WaveformController(this._repository, this._settings, {Elapsed? elapsed})
    : _elapsed = elapsed ?? SystemElapsed();

  /// How much of the past the plots show.
  static const Duration span = Duration(minutes: 5);

  /// The frequencies shown: those of a local earthquake. The ocean's swell, most
  /// of what a broadband sensor on an island records, is below.
  static const FrequencyBand band = (low: 1, high: 10);

  /// How much of it is held: a spectrum stands for the middle of the five
  /// seconds or so it is made from, so the plot's left edge needs what came
  /// before.
  static const Duration _held = Duration(minutes: 5, seconds: 10);

  /// How long a new connection may take to bring what was missed.
  static const Duration _catchUp = Duration(seconds: 10);

  /// How long a choice has to stand before it is connected to.
  static const Duration _settle = Duration(milliseconds: 400);

  /// This many connections within a minute are free; after them the next one
  /// waits until [_spacing] after the last. At most 12 a minute, whatever is
  /// tapped, and never a longer wait than [_spacing].
  static const int _burst = 6;
  static const Duration _spacing = Duration(seconds: 10);

  final WaveformRepository _repository;
  final SettingsStore _settings;
  final Elapsed _elapsed;

  /// The last [span] of [station] and a little more, in µm/s.
  final TraceWindow trace = TraceWindow(span: _held, band: band);
  late final Spectrogram spectrogram = Spectrogram(trace);

  final _Ticks _ticks = _Ticks();
  DateTime _tickedAt = AppTime.utc;
  Timer? _ticker;
  Timer? _connectTimer;
  StreamSubscription<WaveformEvent>? _subscription;

  /// Completes once the last cancelled connection is closed.
  Future<void> _closed = Future.value();

  /// When the connections of the last minute were opened, oldest first; the
  /// newest one stays however old it is.
  final List<Duration> _connects = [];

  /// Goes up whenever the connection wanted changes, so an attempt still
  /// waiting for [_closed] can tell it is no longer the one.
  int _generation = 0;

  var _running = false;
  var _disposed = false;
  Result<List<WaveformStation>>? _stations;
  WaveformStation? _station;

  var _link = _Link.opening;
  DateTime _connectedAt = AppTime.utc;
  var _status = RealtimeStatus.connecting;

  /// The stations to choose from, or null while they load.
  Result<List<WaveformStation>>? get stations => _stations;

  /// The station shown, or null until [loadStations] has found one.
  WaveformStation? get station => _station;

  /// Whether the trace is current.
  ///
  /// Live means a sample no older than the station's are as a rule, never
  /// merely an open connection: a station can go quiet behind one. What the
  /// rule is differs (`WaveformStation.liveLimit`), so a live trace can still be
  /// a minute behind; the sheet says by how much. A new connection first replays
  /// what was missed, so it counts as connecting until it has caught up or
  /// [_catchUp] is over.
  RealtimeStatus get status => _status;

  /// Fires once a second while running, and when the trace is replaced. Never
  /// while stopped: the spectrogram works on every one, seen or not.
  Listenable get ticks => _ticks;

  /// When [ticks] last fired. Both plots end here, so that a moment is at the
  /// same place in both though they paint one after the other.
  DateTime tickedAt() => _tickedAt;

  /// Where [station] is: its city, with its code where two stations share the
  /// city, or outside Taiwan the island or place.
  String nameOf(AppLocalizations l10n, WaveformStation station) {
    final city = station.city;
    if (city == null) return l10n.waveformSite(station.code);
    final sharing = (_stations?.valueOrNull ?? const []).where(
      (s) => s.city == city,
    );
    return sharing.length > 1 ? '$city ${station.code}' : city;
  }

  /// Loads [stations] and shows the one shown last time, or the first when that
  /// one is not sending.
  ///
  /// Once a station is shown, a list that fails to load or comes back empty
  /// changes nothing: [status] already says what the trace is worth.
  Future<void> loadStations() async {
    if (_station == null && _stations != null) {
      _stations = null;
      notifyListeners();
    }
    final result = await _repository.stations();
    final stations = result.valueOrNull ?? const [];
    if (_disposed || (_station != null && stations.isEmpty)) return;
    _stations = result;
    if (stations.isNotEmpty) {
      final last = _settings.getString(SettingKeys.waveformStation);
      _show(
        stations.firstWhere((s) => s.key == last, orElse: () => stations.first),
      );
    }
    notifyListeners();
  }

  /// Shows [station] and remembers it for next time.
  void showStation(WaveformStation station) {
    unawaited(_settings.setString(SettingKeys.waveformStation, station.key));
    _show(station);
  }

  /// Shows [station], from an empty trace unless it is the one shown.
  void _show(WaveformStation station) {
    final shown = _station;
    _station = station;
    if (station.id == shown?.id) return;
    trace.clear();
    _connect();
    notifyListeners();
    _tick();
  }

  /// Connects, resuming a trace kept by [stop] where it ended. Does nothing
  /// while running.
  void start() {
    if (_running) return;
    _running = true;
    _connect();
  }

  /// Closes the connection and keeps the trace.
  void stop() {
    if (!_running) return;
    _running = false;
    _connect();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    _ticks.dispose();
    super.dispose();
  }

  /// Replaces the connection with the one wanted now, which may be none.
  void _connect() {
    final generation = ++_generation;
    final previous = _subscription;
    _subscription = null;
    if (previous != null) _closed = previous.cancel();
    _ticker?.cancel();
    _connectTimer?.cancel();
    _link = _Link.opening;
    _syncStatus();

    final station = _station;
    if (!_running || station == null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncStatus();
      _tick();
    });
    _connectTimer = Timer(_connectDelay(), () async {
      await _closed;
      if (generation != _generation) return;
      _countConnect();
      _subscription = _repository
          .follow(station, since: _since)
          .listen(_onEvent);
    });
  }

  void _tick() {
    _tickedAt = AppTime.utc;
    _ticks.fire();
  }

  /// None for the first connection, so opening the layer is not slowed down.
  Duration _connectDelay() {
    if (_connects.isEmpty) return Duration.zero;
    final now = _elapsed.elapsed;
    final recent = _connects.where((at) => now - at < _minute).length;
    if (recent < _burst) return _settle;
    final wait = _connects.last + _spacing - now;
    return wait > _settle ? wait : _settle;
  }

  void _countConnect() {
    final now = _elapsed.elapsed;
    _connects
      ..removeWhere((at) => now - at >= _minute)
      ..add(now);
  }

  /// The end of the trace held, unless that has left the window — or lies
  /// ahead of now, which would have the server wait for it.
  DateTime _since() {
    final now = AppTime.utc;
    final oldest = now.subtract(_held);
    final newest = trace.newest;
    return newest != null && newest.isAfter(oldest) && newest.isBefore(now)
        ? newest
        : oldest;
  }

  void _onEvent(WaveformEvent event) {
    switch (event) {
      case WaveformConnecting():
        // A retry is a connection too. It does not change [status]: a lost
        // connection stays offline until one succeeds.
        if (_link != _Link.opening) _countConnect();
        return;
      case WaveformConnected():
        if (_link != _Link.idle) _connectedAt = AppTime.utc;
        _link = _Link.up;
      case WaveformSamples(:final start, :final sampleRate, :final values):
        final first = trace.isEmpty;
        trace.add(start, sampleRate, values);
        return _syncStatus(notify: first);
      case WaveformDisconnected():
        // The server drops a connection that has carried nothing for ten
        // minutes, and the next attempt gets another. That is the station's
        // silence going on, so it stays stale until an attempt fails as well.
        _link = _link == _Link.up && _status == RealtimeStatus.stale
            ? _Link.idle
            : _Link.down;
    }
    _syncStatus();
  }

  void _syncStatus({bool notify = false}) {
    final next = _readStatus();
    if (next == _status && !notify) return;
    _status = next;
    if (!_disposed) notifyListeners();
  }

  RealtimeStatus _readStatus() {
    if (_link == _Link.opening) return RealtimeStatus.connecting;
    if (_link == _Link.down) return RealtimeStatus.offline;
    final now = AppTime.utc;
    final newest = trace.newest;
    final limit = _station?.liveLimit ?? Duration.zero;
    // A station whose clock is ahead is no more current than one behind.
    if (newest != null && now.difference(newest).abs() < limit) {
      return RealtimeStatus.live;
    }
    return now.difference(_connectedAt) < _catchUp
        ? RealtimeStatus.connecting
        : RealtimeStatus.stale;
  }
}

const Duration _minute = Duration(minutes: 1);

enum _Link {
  /// No attempt has ended yet.
  opening,
  up,

  /// Dropped by the server behind a silent station, not yet back.
  idle,
  down,
}

final class _Ticks extends ChangeNotifier {
  void fire() => notifyListeners();
}
