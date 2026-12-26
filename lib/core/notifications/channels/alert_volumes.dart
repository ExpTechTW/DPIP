/// The volume each alert category plays on, as the user chose it, and the
/// channel that sends each alert to — Android only.
library;

import 'dart:io';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/alert_volume_category.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The user's volume choice per [AlertVolumeCategory], and what it means for
/// every alert channel.
///
/// Android fixes a channel's volume when it is created, so a choice of volume
/// is a choice between a catalogue channel and its twin on the other volume
/// (`NotificationChannels.volumeTwins`) — or, on an install where an older
/// build created the catalogue channel on the wrong volume and it has been
/// replaced ([replaced]), between its replacement
/// (`NotificationChannels.replacementOf`) and the twin. Two places act on
/// that choice:
///
/// - **Pushes**, which the server sends to shared topics under the catalogue's
///   channel. They are moved natively, before awesome_notifications_fcm reads
///   them (`AlertVolumeRemap.kt`), and often in a process with no Flutter
///   engine — so [mirror] hands the native side the whole table, [routes], on
///   every start and on every change.
/// - **Alerts the app posts itself**, which ask [channelKeyFor].
///
/// No choice is the catalogue's own volume for every channel — what each
/// alert played on before there was a choice, except on an install an older
/// build gave another one, which is what its replacement is for. Only a choice
/// that differs from that is stored, so an alert whose default ever changed
/// would follow it.
///
/// Off Android there is nothing to choose: iOS has no per-alert volume, and
/// every answer here is the catalogue's.
class AlertVolumes extends ChangeNotifier {
  AlertVolumes(this._settings, {MethodChannel? channel, bool? isAndroid})
    : _channel =
          channel ?? const MethodChannel('com.exptech.dpip/alert_volume'),
      _isAndroid = isAndroid ?? Platform.isAndroid {
    _choices = _decode(_settings.getStringList(SettingKeys.alertVolumes));
  }

  final SettingsStore _settings;
  final MethodChannel _channel;
  final bool _isAndroid;
  late Map<AlertVolumeCategory, ChannelAudioUsage> _choices;
  Set<String> _replaced = const {};

  /// The catalogue channels this install has replaced
  /// (`PlainChannels.replacedAmong`): an alert for one of them goes to its
  /// replacement wherever it would have gone to the channel itself, because
  /// that is gone — or about to be — and awesome refuses an alert for a
  /// channel that does not exist. Set at start, once the replacements exist.
  Set<String> get replaced => _replaced;
  set replaced(Set<String> keys) {
    if (setEquals(keys, _replaced)) return;
    _replaced = Set.unmodifiable(keys);
    notifyListeners();
  }

  /// Whether there is a volume to choose on this platform.
  bool get applies => _isAndroid;

  /// The volume every alert of [category] plays on with no choice made, or
  /// null when they differ — the major one on the alarm volume, the general
  /// one on the notification volume.
  static ChannelAudioUsage? defaultOf(AlertVolumeCategory category) {
    final usages = {
      for (final key in category.channelKeys)
        if (NotificationChannels.byKey(key) case final channel?)
          PlainChannels.usageOf(channel),
    };
    return usages.length == 1 ? usages.single : null;
  }

  /// What the user chose for [category], or null for its default — which is
  /// also the answer off Android.
  ChannelAudioUsage? choiceOf(AlertVolumeCategory category) =>
      _isAndroid ? _choices[category] : null;

  /// Chooses [usage] for every alert of [category]; null goes back to its
  /// default. Stored, then handed to the native side for the pushes.
  ///
  /// A no-op off Android.
  Future<void> choose(
    AlertVolumeCategory category,
    ChannelAudioUsage? usage,
  ) async {
    if (!_isAndroid) return;
    final stored = usage == defaultOf(category) ? null : usage;
    if (stored == _choices[category]) return;
    final next = {..._choices};
    if (stored == null) {
      next.remove(category);
    } else {
      next[category] = stored;
    }
    _choices = next;
    Log.info(
      'notifications: ${category.name} alerts now on '
      '${stored?.name ?? 'their default volume'}',
    );
    notifyListeners();
    if (next.isEmpty) {
      await _settings.remove(SettingKeys.alertVolumes);
    } else {
      await _settings.setStringList(SettingKeys.alertVolumes, _encode(next));
    }
    await mirror();
  }

  /// The channel an alert for [channelKey] is posted to: the twin when the
  /// user chose the twin's volume, else the catalogue channel's own volume —
  /// the catalogue channel itself, or its replacement once it has been
  /// [replaced].
  ///
  /// Takes a twin or a replacement as readily as a catalogue key, and answers
  /// [channelKey] unchanged for a channel that plays nothing or is unknown,
  /// and everywhere off Android.
  String channelKeyFor(String channelKey) {
    if (!_isAndroid) return channelKey;
    final logical = NotificationChannels.logicalKeyOf(channelKey);
    final expected = switch (NotificationChannels.byKey(logical)) {
      final channel? => PlainChannels.usageOf(channel),
      null => null,
    };
    if (expected == null) return channelKey;
    final own = _replaced.contains(logical)
        ? NotificationChannels.replacementOf(logical)?.channelKey ?? logical
        : logical;
    final twin = NotificationChannels.twinOf(logical);
    final category = AlertVolumeCategory.of(logical);
    if (twin == null || category == null) return own;
    final chosen = _choices[category] ?? expected;
    return chosen == expected ? own : twin.channelKey!;
  }

  /// For every audible channel — catalogue key, twin and replacement alike —
  /// the channel a push for it goes to, wherever that is not the channel
  /// itself.
  ///
  /// Every direction, so that a push naming any one ends on the right one;
  /// with no choice and nothing replaced, that is each twin back to its
  /// catalogue channel, and nothing moves. A replaced channel always has a
  /// route, to its replacement when nothing else is chosen.
  Map<String, String> get routes => {
    for (final channel in NotificationChannels.channels)
      if (PlainChannels.usageOf(channel) != null)
        for (final key in [
          channel.channelKey!,
          ?NotificationChannels.twinOf(channel.channelKey!)?.channelKey,
          if (_replaced.contains(channel.channelKey))
            ?NotificationChannels.replacementOf(channel.channelKey!)
                ?.channelKey,
        ])
          if (channelKeyFor(key) case final to when to != key) key: to,
  };

  /// Each [replaced] channel and its replacement: where its pushes go when
  /// their route cannot be taken — the twin chosen is turned off, or the
  /// replacement itself is. Never the old channel, which is gone.
  Map<String, String> get replacements => {
    for (final key in _replaced)
      if (NotificationChannels.replacementOf(key) case final replacement?)
        key: replacement.channelKey!,
  };

  /// Hands [routes] and [replacements] to the native side, which reads them
  /// for every push; true once they are there.
  ///
  /// Android only, and best-effort: a failure is logged and leaves the last
  /// table that did arrive — the next start or change sends it again. The
  /// native side moves a push only to a channel that exists, and to a twin
  /// only when it is on, so a table sent before the twins were created cannot
  /// lose an alert.
  Future<bool> mirror() async {
    if (!_isAndroid) return false;
    final table = routes;
    try {
      await _channel.invokeMethod<int>('setRoutes', {
        'routes': table,
        'replacements': replacements,
      });
      return true;
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mirroring alert volumes');
      return false;
    } on MissingPluginException {
      // An engine that never registered the channel (tests, a background
      // engine) has no pushes to move.
      return false;
    }
  }

  /// `<category>=<usage>` per choice, by name — readable in the debug page,
  /// and a renamed or dropped category is simply ignored on the way back.
  static List<String> _encode(
    Map<AlertVolumeCategory, ChannelAudioUsage> map,
  ) => [
    for (final MapEntry(:key, :value) in map.entries)
      '${key.name}=${value.name}',
  ];

  static Map<AlertVolumeCategory, ChannelAudioUsage> _decode(
    List<String>? stored,
  ) {
    final choices = <AlertVolumeCategory, ChannelAudioUsage>{};
    for (final entry in stored ?? const <String>[]) {
      final [name, usage] = switch (entry.split('=')) {
        [final a, final b] => [a, b],
        _ => const ['', ''],
      };
      final category = AlertVolumeCategory.values.asNameMap()[name];
      final choice = ChannelAudioUsage.values.asNameMap()[usage];
      if (category != null && choice != null) choices[category] = choice;
    }
    return choices;
  }
}
