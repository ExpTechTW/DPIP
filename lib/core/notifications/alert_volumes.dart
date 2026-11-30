/// The volume each alert category plays on, as the user chose it, and the
/// channel that sends each alert to — Android only.
library;

import 'dart:io';

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/alert_volume_category.dart';
import 'package:dpip/core/notifications/notification_channels.dart';
import 'package:dpip/core/notifications/plain_channels.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The user's volume choice per [AlertVolumeCategory], and what it means for
/// every alert channel.
///
/// Android fixes a channel's volume when it is created, so a choice of volume
/// is a choice between a catalogue channel and its twin on the other volume
/// (`NotificationChannels.volumeTwins`). Two places act on that choice:
///
/// - **Pushes**, which the server sends to shared topics under the catalogue's
///   channel. They are moved natively, before awesome_notifications_fcm reads
///   them (`AlertVolumeRemap.kt`), and often in a process with no Flutter
///   engine — so [mirror] hands the native side the whole table, [routes], on
///   every start and on every change.
/// - **Alerts the app posts itself**, which ask [channelKeyFor].
///
/// No choice is the catalogue's own volume for every channel — exactly what
/// each alert played on before there was a choice. Only a choice that differs
/// from that is stored, so an alert whose default ever changed would follow it.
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

  /// The channel an alert for [channelKey] is posted to: the catalogue
  /// channel itself, or its twin when the user chose the twin's volume.
  ///
  /// Takes a twin as readily as a catalogue key, and answers [channelKey]
  /// unchanged for a channel with no choice, and everywhere off Android.
  String channelKeyFor(String channelKey) {
    if (!_isAndroid) return channelKey;
    final logical = NotificationChannels.logicalKeyOf(channelKey);
    final twin = NotificationChannels.twinOf(logical);
    final category = AlertVolumeCategory.of(logical);
    if (twin == null || category == null) return channelKey;
    final choice = _choices[category];
    if (choice == null) return logical;
    return PlainChannels.usageOf(twin) == choice ? twin.channelKey! : logical;
  }

  /// For every channel with a twin, catalogue key and twin alike, the channel
  /// a push for it goes to — wherever that is not the channel itself.
  ///
  /// Both directions, so that a push naming either one ends on the right
  /// one; with no choice at all, that is each twin back to its catalogue
  /// channel, and nothing moves.
  Map<String, String> get routes => {
    for (final twin in NotificationChannels.volumeTwins)
      for (final key in [
        NotificationChannels.logicalKeyOf(twin.channelKey!),
        twin.channelKey!,
      ])
        if (channelKeyFor(key) case final to when to != key) key: to,
  };

  /// Hands [routes] to the native side, which reads it for every push.
  ///
  /// Android only, and best-effort: a failure is logged and leaves the last
  /// table that did arrive — the next start or change sends it again. The
  /// native side moves a push only to a twin that exists and is on, so a
  /// table sent before the twins were created cannot lose an alert.
  Future<void> mirror() async {
    if (!_isAndroid) return;
    final table = routes;
    try {
      await _channel.invokeMethod<int>('setRoutes', {'routes': table});
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mirroring alert volumes');
    } on MissingPluginException {
      // An engine that never registered the channel (tests, a background
      // engine) has no pushes to move.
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
