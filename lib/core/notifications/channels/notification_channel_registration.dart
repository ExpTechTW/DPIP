/// Registering the notification channels with the OS and with awesome.
library;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/notifications/channels/retired_channels.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';

/// Registers the channel catalogue once per launch, whatever an older build
/// left behind.
class NotificationChannelRegistration {
  const NotificationChannelRegistration(
    this._settings,
    this._plainChannels, {
    required this._isAndroid,
  });

  final SettingsStore _settings;

  /// The Android channels under the plain keys FCM's own renderer looks up.
  final PlainChannels _plainChannels;

  final bool _isAndroid;

  /// The channels this platform registers: on Android the catalogue — with
  /// each channel in [replaced] swapped for its replacement — and its volume
  /// twins, elsewhere the catalogue alone. A twin exists only so that Android
  /// can play an alert on the other volume, and a replacement only because
  /// Android cannot move a channel an older build created to another one.
  List<NotificationChannel> _channelsReplacing(Set<String> replaced) =>
      _isAndroid
      ? NotificationChannels.androidChannelsReplacing(replaced)
      : NotificationChannels.channels;

  /// Registers every channel, one bad channel costing only itself: how many
  /// there are and how many were rejected, and the channels an older build
  /// left on the wrong volume.
  Future<
    ({
      ({int total, int rejected}) channels,
      Map<String, ChannelAudioUsage?> replaced,
    })
  >
  register() async {
    // Before anything is created: which channels an older build left on the
    // wrong volume, or were moved off it on an earlier start. Each is
    // replaced by a channel on the right volume, and never registered again —
    // registering it would bring the deleted channel back as it was.
    final replaced = await _plainChannels.replaced(
      NotificationChannels.channels,
    );
    final channels = _channelsReplacing(replaced.keys.toSet());

    // First, before awesome registers anything. Whoever creates a plain id
    // first decides how it sounds for good — Android freezes a channel's
    // sound, and deleting it and creating the same id again brings the old one
    // back — and awesome puts every channel on the notification volume,
    // whatever `defaultRingtoneType` says. On a fresh install this creates
    // every plain id on the volume the catalogue asks for, and awesome adopts
    // them; on an upgrade they all exist already and it changes nothing,
    // except to create the replacement of any channel an older build left on
    // the wrong volume, with that channel's own settings.
    await _plainChannels.ensure(channels, groups: NotificationChannels.groups);

    final registered = await _registerBatch(channels);

    final rejected = <String>[];
    NotificationChannel? seed;
    if (!registered) {
      seed = await _registerSeed(channels, rejected);
      if (seed == null) {
        Log.error(
          'notifications: no channel could be registered — every one was '
          'rejected. Alerts will not be delivered.',
        );
        return (
          channels: (total: channels.length, rejected: channels.length),
          replaced: replaced,
        );
      }
    }

    // Android freezes a created channel's behaviour — sound included — so a
    // changed definition cannot simply be pushed. awesome's own update path
    // makes it worse: a forced update deletes the channel under its plain key
    // and recreates it under `<key>_<digest>`, an id FCM's system-tray renders
    // can never find. The backend's pushes carry an FCM `notification` block,
    // so background delivery is exactly that path — and every upgraded install
    // fell back to the system default sound.
    //
    // The catalogue version therefore means **remove everything and register
    // again**: `removeChannel` deletes both the plain and the hashed variant
    // plus the registry entry, so each re-registration takes the "created"
    // branch — plain key, current sound files, no hash suffix ever.
    final stored = _settings.getInt(SettingKeys.channelVersion) ?? 0;
    final outdated = stored < NotificationChannels.version;

    // On the happy path this only runs when the catalogue changed. On the
    // degraded path it always runs, because it is what registers the channels
    // the seed did not.
    if (outdated || !registered) {
      if (outdated && registered) {
        await _purge(channels, rejected);
      }
      await _registerEach(channels, rejected, seed: seed);
    }

    if (rejected.isNotEmpty) {
      Log.error(
        'notifications: ${rejected.length} of ${channels.length} channel(s) '
        'rejected — ${rejected.join(', ')}. The rest are registered.',
      );
    }
    if (outdated) {
      await _settings.setInt(
        SettingKeys.channelVersion,
        NotificationChannels.version,
      );
    }

    // FCM renders background pushes itself against the PLAIN channel id, a
    // lookup that must not depend on how awesome hashed or re-hashed its own
    // channels this launch. Mirror the catalogue under plain keys again, after
    // every purge and re-registration above has settled: a channel the purge
    // deleted and awesome then rejected is put back here.
    await _plainChannels.ensure(channels, groups: NotificationChannels.groups);
    // Last, so nothing above can re-create what it deletes.
    await RetiredChannels().sweep();
    return (
      channels: (total: channels.length, rejected: rejected.length),
      replaced: replaced,
    );
  }

  /// The normal path is one batch call — the same one this always made.
  ///
  /// What changed is what happens when it fails. `initialize` validates every
  /// channel natively and throws on the first it rejects, so one bad sound or
  /// icon used to leave the app with **no channels at all** and no push
  /// transport either (the exception aborted the rest of `init`). For an app
  /// whose reason to exist is earthquake alerts, "one typo silences every
  /// notification" is not an acceptable failure mode, and the anonymous
  /// `PlatformException` said nothing about which channel caused it.
  ///
  /// So a batch failure falls through to registering them one at a time,
  /// which costs only the offending channel and names it in the log.
  Future<bool> _registerBatch(List<NotificationChannel> channels) async {
    try {
      await AwesomeNotifications().initialize(
        NotificationChannels.icon,
        channels,
        channelGroups: NotificationChannels.groups,
        debug: kDebugMode,
      );
      return true;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'channel batch rejected — isolating');
      return false;
    }
  }

  /// `initialize` requires at least one channel, so the isolation pass starts
  /// by finding any single channel it will accept; that one seeds the plugin
  /// and the rest go in through `setChannel` ([_registerEach]). Returns it, or
  /// null when none was accepted; every channel refused on the way is added to
  /// [rejected].
  Future<NotificationChannel?> _registerSeed(
    List<NotificationChannel> channels,
    List<String> rejected,
  ) async {
    for (final channel in channels) {
      try {
        await AwesomeNotifications().initialize(
          NotificationChannels.icon,
          [channel],
          channelGroups: NotificationChannels.groups,
          debug: kDebugMode,
        );
        return channel;
      } catch (error, stackTrace) {
        rejected.add(channel.channelKey ?? '?');
        Log.handle(error, stackTrace, 'channel ${channel.channelKey}');
      }
    }
    return null;
  }

  /// Deletes every channel not in [rejected], so that registering it again
  /// takes the "created" branch.
  Future<void> _purge(
    List<NotificationChannel> channels,
    List<String> rejected,
  ) async {
    var purged = true;
    for (final channel in channels) {
      if (rejected.contains(channel.channelKey)) continue;
      try {
        await AwesomeNotifications().removeChannel(channel.channelKey!);
      } catch (error, stackTrace) {
        purged = false;
        Log.handle(error, stackTrace, 'purging ${channel.channelKey}');
      }
    }
    if (!purged) {
      Log.error(
        'notifications: channel purge incomplete — stale sounds may '
        'persist on upgraded installs until the next launch',
      );
    }
  }

  /// Registers the channels one at a time, all but [seed] and those already in
  /// [rejected]; one that is refused joins [rejected].
  Future<void> _registerEach(
    List<NotificationChannel> channels,
    List<String> rejected, {
    required NotificationChannel? seed,
  }) async {
    for (final channel in channels) {
      if (identical(channel, seed)) continue;
      if (rejected.contains(channel.channelKey)) continue;
      try {
        await AwesomeNotifications().setChannel(channel);
      } catch (error, stackTrace) {
        rejected.add(channel.channelKey ?? '?');
        Log.handle(error, stackTrace, 'channel ${channel.channelKey}');
      }
    }
  }
}
