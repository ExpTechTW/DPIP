/// The way from a decided [LiveUpdatePresentation] to the native notifier
/// that posts it (`LiveUpdateChannel.kt`).
///
/// The channel is attached to every engine, the background one a push for a
/// terminated app runs on included — see `DpipApplication.kt`. Android only:
/// elsewhere every call answers [LiveUpdateOutcome.unsupported] without
/// touching a platform channel.
library;

import 'dart:io';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:flutter/services.dart';

/// What became of a Live Update, as the native side reports it.
enum LiveUpdateOutcome {
  /// Drawn, or redrawn in place.
  posted('posted'),

  /// Not Android, or below Android 16.
  unsupported('unsupported'),

  /// Notifications are off for the app, or the user blocked the Live
  /// Update's own channel.
  disabled('disabled'),

  /// The user turned promoted notifications off for the app.
  notPromotable('notPromotable'),

  /// The user swiped this event's Live Update away.
  dismissed('dismissed'),

  /// A push of the same event with a `ts` at least as late was already
  /// applied, so this one was dropped.
  outdated('outdated'),

  /// The push is for an earthquake past `liveUpdateMaxAge`, delivered too
  /// late to be about anything still going.
  expired('expired'),

  /// The push's `lu` field could not be read. Never from native code.
  unreadable('unreadable'),

  /// The call itself failed.
  failed('failed');

  const LiveUpdateOutcome(this.wire);

  /// The word the native side answers with.
  final String wire;

  static LiveUpdateOutcome fromWire(String? wire) => values.firstWhere(
    (outcome) => outcome.wire == wire,
    orElse: () => failed,
  );
}

/// Posts Live Updates through the native notifier.
class LiveUpdateNotifier {
  LiveUpdateNotifier({MethodChannel? channel, bool? isAndroid})
    : _channel = channel ?? const MethodChannel(channelName),
      _isAndroid = isAndroid ?? Platform.isAndroid;

  /// The name `LiveUpdateChannel.NAME` registers.
  static const String channelName = 'com.exptech.dpip/live_update';

  final MethodChannel _channel;
  final bool _isAndroid;

  /// Draws [presentation]. [clockOffset] is calibrated minus device time
  /// (`AppTime.calibratedTimeOffset`): the system counts the chronometer down
  /// against the device clock, so every instant crosses over on that clock.
  Future<LiveUpdateOutcome> post(
    LiveUpdatePresentation presentation, {
    required Duration clockOffset,
  }) => _call(
    'post',
    liveUpdateArguments(presentation, clockOffset: clockOffset),
  );

  /// Takes the Live Update for [key] ([liveUpdateKey]) down now, and its
  /// pending arrival redraw with it. What it remembers about the event — the
  /// last `ts` applied, a dismissal — stays: this removes a drawing, it does
  /// not forget an event. Nothing happens off Android or with no such
  /// notification.
  Future<void> cancel(String key) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancel', key);
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live update: cancel');
    } on MissingPluginException {
      Log.warning('live update: no native channel on this engine');
    }
  }

  /// Opens the system page that turns the Live Update off or back on — the
  /// most specific one the device has (`LiveUpdateSettings.kt`) — and answers
  /// which: `promotion`, `channel`, `notifications`, `appDetails`, or `none`
  /// when nothing opened (off Android, below Android 16, or no channel).
  Future<String> openSettings() async {
    if (!_isAndroid) return 'none';
    try {
      return await _channel.invokeMethod<String>('openSettings') ?? 'none';
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live update: openSettings');
    } on MissingPluginException {
      Log.warning('live update: no native channel on this engine');
    }
    return 'none';
  }

  /// Whether a Live Update could be drawn right now; [LiveUpdateOutcome.posted]
  /// means it could. Draws nothing.
  Future<LiveUpdateOutcome> availability() => _call('availability');

  /// Whether this device can show a Live Update, as the notify backend is
  /// told (`LiveUpdateRegistration`): true when promoted notifications are
  /// allowed for the app and notifications are on, false when either is off,
  /// and null when the question does not apply — below Android 16, off
  /// Android — or the channel could not answer.
  Future<bool?> capable() async => switch (await availability()) {
    LiveUpdateOutcome.posted => true,
    LiveUpdateOutcome.disabled || LiveUpdateOutcome.notPromotable => false,
    _ => null,
  };

  /// Where the device is, as far as the app has stored it: the pinned
  /// township's point while a township is set by hand, else the last fix it
  /// reported (`LiveUpdateObserver.kt`). Null when there is none, off
  /// Android, or when the channel is missing.
  ///
  /// Native, because these are the stores every path writes — the foreground
  /// app, the background reporter and the heartbeat — and the only ones a
  /// terminated app's background engine can read without opening Flutter's
  /// database or asking for a fix.
  Future<LatLng?> observer() async {
    if (!_isAndroid) return null;
    try {
      final point = await _channel.invokeMapMethod<String, Object?>('observer');
      final lat = point?['lat'];
      final lng = point?['lng'];
      if (lat is! double || lng is! double) return null;
      return LatLng(lat, lng);
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live update: observer');
    } on MissingPluginException {
      Log.warning('live update: no native channel on this engine');
    }
    return null;
  }

  Future<LiveUpdateOutcome> _call(String method, [Object? arguments]) async {
    if (!_isAndroid) return LiveUpdateOutcome.unsupported;
    try {
      return LiveUpdateOutcome.fromWire(
        await _channel.invokeMethod<String>(method, arguments),
      );
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'live update: $method');
    } on MissingPluginException {
      Log.warning('live update: no native channel on this engine');
    }
    return LiveUpdateOutcome.failed;
  }
}

/// [presentation] as `LiveUpdateSpec.fromArguments` reads it, its instants
/// moved onto the device clock by [clockOffset].
Map<String, Object?> liveUpdateArguments(
  LiveUpdatePresentation presentation, {
  required Duration clockOffset,
}) {
  int onDevice(DateTime calibrated) =>
      calibrated.millisecondsSinceEpoch - clockOffset.inMilliseconds;
  final tile = presentation.tile;
  final chip = presentation.chip;
  return {
    'key': presentation.key,
    'ts': presentation.ts,
    'title': presentation.title,
    'subText': presentation.subText,
    'lines': presentation.lines,
    'accent': presentation.accent,
    'maxMarkerColor': presentation.maxMarkerColor,
    'tile': {
      'digit': tile.digit,
      'suffix': tile.suffix,
      'background': tile.background,
      'foreground': tile.foreground,
      'ringed': tile.ringed,
    },
    ...switch (chip) {
      LiveUpdateCountdown(:final arrival, :final arrivedText) => {
        'countdownUntil': onDevice(arrival),
        'arrivedText': arrivedText,
      },
      LiveUpdateChipText(:final text) => {'chipText': text},
    },
    'metrics': {
      'subText': presentation.metrics.subText,
      'critical': presentation.metrics.criticalIndex,
      'items': [
        for (final metric in presentation.metrics.metrics)
          {
            'label': metric.label,
            ...switch (metric.value) {
              LiveUpdateMetricText(:final text) => {'text': text},
              LiveUpdateMetricCountdown(:final arrival, :final arrivedText) => {
                'countdownUntil': onDevice(arrival),
                'arrivedText': arrivedText,
              },
            },
          },
      ],
    },
    'expiresAt': onDevice(presentation.expiresAt),
    'timeoutAt': switch (presentation.timeoutAt) {
      final DateTime at => onDevice(at),
      null => null,
    },
    'ended': presentation.ended,
    'channelName': presentation.channelName,
    'channelDescription': presentation.channelDescription,
  };
}
