import 'dart:async';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';
import 'package:flutter/services.dart';

/// Plays a scenario on this device: resolves the observer and the travel-time
/// table the app already has, plans the times, and drives the runner.
final class DeviceLiveActivityScenarioLauncher
    implements LiveActivityScenarioLauncher {
  DeviceLiveActivityScenarioLauncher({
    required LiveActivityRunner runner,
    required this._table,
    required this._observer,
    required this._now,
    Future<void> Function(Duration)? sleep,
  }) : _runner = runner,
       _player = LiveActivityScenarioPlayer(runner, sleep: sleep);

  final LiveActivityRunner _runner;
  final Future<SeismicTravelTimeTable> _table;
  final Future<LatLng?> Function() _observer;
  final DateTime Function() _now;
  final LiveActivityScenarioPlayer _player;

  @override
  LiveActivityPlatform get platform => _runner.platform;

  @override
  Future<LiveActivityPlayResult> play(LiveActivityScenario scenario) async {
    if (_player.isPlaying) return LiveActivityPlayResult.failed;
    // A table that is still loading, or failed to, only costs the origin
    // adjustment: the scenario still plays, with the countdown it gets.
    SeismicTravelTimeTable? table;
    try {
      table = await _table.timeout(const Duration(seconds: 2));
    } on Object {
      table = null;
    }
    final plan = planLiveActivityScenario(
      scenario,
      now: _now(),
      observer: await _observer(),
      table: table,
    );
    return _player.play(plan);
  }

  @override
  Future<void> stop() => _player.stop();
}

/// The iOS runner: `ios/Runner/EEWLiveActivityScenarioPlugin.swift`, which
/// requests, updates and ends each Live Activity with ActivityKit by its
/// eventId, keeps the app alive in the background while any is up, and ends
/// them all if it cannot.
final class IosLiveActivityRunner implements LiveActivityRunner {
  const IosLiveActivityRunner({MethodChannel? channel})
    : _channel =
          channel ??
          const MethodChannel('com.exptech.dpip/live_activity_scenario');

  final MethodChannel _channel;

  @override
  LiveActivityPlatform get platform => LiveActivityPlatform.ios;

  /// The native side answers true, or a `visibility` error when iOS refused
  /// because the app is not in front, or a `refused` error naming any other
  /// reason.
  @override
  Future<LiveActivityStart> start(
    LiveActivitySource source,
    String eventId,
    String d, {
    DateTime? staleAt,
  }) async {
    try {
      final started = await _channel.invokeMethod<bool>('start', {
        'provider': source.provider,
        'eventId': eventId,
        'd': d,
        'staleAt': staleAt?.millisecondsSinceEpoch,
      });
      return started ?? false
          ? LiveActivityStart.started
          : LiveActivityStart.failed;
    } on MissingPluginException {
      return LiveActivityStart.failed;
    } on PlatformException catch (error) {
      Log.warning(
        'Live Activity scenario: start refused (${error.code}: '
        '${error.message})',
      );
      return error.code == 'visibility'
          ? LiveActivityStart.notInForeground
          : LiveActivityStart.failed;
    }
  }

  @override
  Future<bool> update(String eventId, String d, {DateTime? staleAt}) => _call(
    'update',
    {'eventId': eventId, 'd': d, 'staleAt': staleAt?.millisecondsSinceEpoch},
  );

  @override
  Future<void> end(
    String eventId,
    String d, {
    required Duration dismissAfter,
  }) => _call('end', {
    'eventId': eventId,
    'd': d,
    'dismissAfterMs': dismissAfter.inMilliseconds,
  });

  Future<bool> _call(String method, Map<String, Object?> arguments) async {
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      Log.warning('Live Activity scenario: $method failed (${error.code})');
      return false;
    }
  }
}
