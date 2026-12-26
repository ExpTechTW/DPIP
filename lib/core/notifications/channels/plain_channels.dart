/// Mirrors the notification catalogue to Android under plain channel keys.
///
/// FCM renders background pushes **itself** whenever the payload carries an
/// FCM `notification` block, and it resolves `android_channel_id` against
/// plain, un-hashed channel IDs. awesome's own channels are keyed by a hash
/// of their model — invisible to that lookup. Without this mirror, every
/// background push falls back to the system default channel: the system
/// sound, regardless of what the catalogue says.
///
/// It is also where a channel an older build created on the wrong volume is
/// moved to one on the right volume ([replacedAmong], [retireReplaced]).
///
/// Best-effort by design: a failure leaves background pushes on the fallback
/// channel rather than breaking the app, and the call is a no-op off Android.
library;

import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:flutter/services.dart';

/// The Android audio stream a channel's sound plays on, which is also the
/// volume slider that controls it.
enum ChannelAudioUsage {
  /// `AudioAttributes.USAGE_ALARM` — the alarm volume.
  alarm(4),

  /// `AudioAttributes.USAGE_NOTIFICATION` — the notification volume.
  notification(5);

  const ChannelAudioUsage(this.android);

  /// The `AudioAttributes.USAGE_*` constant.
  final int android;

  /// The value for [android], or null for a usage no DPIP build creates.
  static ChannelAudioUsage? fromAndroid(int android) {
    for (final usage in values) {
      if (usage.android == android) return usage;
    }
    return null;
  }
}

/// A channel whose sound plays on another stream than the catalogue asks for.
///
/// Always an older build's doing — see [PlainChannels.replacedAmong].
class ChannelUsageMismatch {
  const ChannelUsageMismatch({
    required this.key,
    required this.actual,
    required this.expected,
  });

  final String key;

  /// The stream it plays on.
  final ChannelAudioUsage actual;

  /// The stream [PlainChannels.usageOf] gives it.
  final ChannelAudioUsage expected;

  @override
  bool operator ==(Object other) =>
      other is ChannelUsageMismatch &&
      other.key == key &&
      other.actual == actual &&
      other.expected == expected;

  @override
  int get hashCode => Object.hash(key, actual, expected);

  @override
  String toString() => '$key: ${actual.name} instead of ${expected.name}';
}

class PlainChannels {
  PlainChannels({MethodChannel? channel, bool? isAndroid})
    : _channel =
          channel ??
          const MethodChannel('com.exptech.dpip/plain_notification_channels'),
      _isAndroid = isAndroid ?? Platform.isAndroid;

  final MethodChannel _channel;
  final bool _isAndroid;

  /// The stream [channel] is meant to play on, or null when it plays nothing.
  ///
  /// The catalogue decides, through `defaultRingtoneType`: the alerts marked
  /// [DefaultRingtoneType.Alarm] are the ones that must be heard at the alarm
  /// volume, and everything else — reports, monitors, general weather — plays
  /// at the notification volume like any other app's notification, and goes
  /// quiet with it.
  static ChannelAudioUsage? usageOf(NotificationChannel channel) {
    if (!(channel.playSound ?? true)) return null;
    return channel.defaultRingtoneType == DefaultRingtoneType.Alarm
        ? ChannelAudioUsage.alarm
        : ChannelAudioUsage.notification;
  }

  /// Creates any plain-key channel from [channels], and any group from
  /// [groups], that does not exist yet.
  ///
  /// Existing channels are never rewritten: Android freezes created channels'
  /// behaviour, and the user may have tuned them in the OS UI. So whatever
  /// creates a plain id first decides how it sounds for good — which is why
  /// `NotificationService` calls this before awesome registers anything (see
  /// `PlainChannelsChannel.kt`).
  ///
  /// A replacement ([NotificationChannels.replacementOf]) is created from the
  /// channel it replaces, while that still exists: the user's own settings on
  /// it — whether it is on at all, its sound, vibration and the rest — carry
  /// over, and only the volume is the catalogue's.
  Future<void> ensure(
    List<NotificationChannel> channels, {
    List<NotificationChannelGroup> groups = const [],
  }) async {
    if (!_isAndroid || channels.isEmpty) return;
    try {
      await _channel.invokeMethod<int>('ensure', {
        'groups': [
          for (final group in groups)
            {'id': group.channelGroupKey, 'name': group.channelGroupName},
        ],
        'channels': [for (final channel in channels) _payload(channel)],
      });
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'mirroring plain notification channels');
    } on MissingPluginException {
      // An engine that never registered the channel (tests, hot restarts
      // into a fresh messenger) simply skips the mirror.
    }
  }

  /// The channels of [catalogue] this install moves to their replacement,
  /// each with the stream it played on as Android last reported it (null once
  /// it is gone) — read from the system, then [replacedAmong].
  ///
  /// Empty off Android, and whenever the answer cannot be read: a channel that
  /// cannot be checked is not moved.
  Future<Map<String, ChannelAudioUsage?>> replaced(
    List<NotificationChannel> catalogue,
  ) async {
    if (!_isAndroid || catalogue.isEmpty) return const {};
    try {
      final existing = await _list();
      final usages = await _channel.invokeMapMethod<String, int>('usages', {
        'ids': [
          for (final channel in catalogue)
            if (usageOf(channel) != null) channel.channelKey,
        ],
      });
      return replacedAmong(
        catalogue,
        existing: existing,
        usages: usages ?? const {},
      );
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading notification channel usages');
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// The channels of [catalogue] that are, or now become, replaced by
  /// [NotificationChannels.replacementOf], each with the stream it plays on
  /// by [usages] (null when it is not there).
  ///
  /// Android freezes a channel's audio attributes at creation, and deleting it
  /// and creating the same id again brings the old one back — so an install
  /// whose plain ids an older build created keeps that build's volumes through
  /// every update, and the only way onto the catalogue's volume is another
  /// channel. A channel is replaced when:
  ///
  /// - its replacement is in [existing]. Only this migration creates one, so
  ///   that is the lasting mark of a channel moved before — whether or not the
  ///   channel itself is still there to delete; or
  /// - [usages] — `AudioAttributes` usages keyed by channel id, as the system
  ///   reports them — puts it on another stream than [usageOf]
  ///   ([mismatchesAmong]).
  ///
  /// A channel missing from both is not replaced: [ensure] creates it fresh,
  /// on the right stream.
  static Map<String, ChannelAudioUsage?> replacedAmong(
    Iterable<NotificationChannel> catalogue, {
    required Set<String> existing,
    required Map<String, int> usages,
  }) {
    final mismatched = {
      for (final mismatch in mismatchesAmong(catalogue, usages))
        mismatch.key: mismatch.actual,
    };
    return {
      for (final channel in catalogue)
        if (NotificationChannels.replacementOf(channel.channelKey!)
            case final replacement?
            when mismatched.containsKey(channel.channelKey) ||
                existing.contains(replacement.channelKey))
          channel.channelKey!: switch (usages[channel.channelKey]) {
            final int usage => ChannelAudioUsage.fromAndroid(usage),
            null => null,
          },
    };
  }

  /// Those of [replaced] whose replacement exists — read after [ensure] had
  /// its chance to create them. One that could not be created leaves its
  /// channel where it is, in use, until a later start manages it.
  Future<Map<String, ChannelAudioUsage?>> replacementsPresent(
    Map<String, ChannelAudioUsage?> replaced,
  ) async {
    if (!_isAndroid || replaced.isEmpty) return const {};
    try {
      final existing = await _list();
      return {
        for (final MapEntry(:key, :value) in replaced.entries)
          if (existing.contains(
            NotificationChannels.replacementOf(key)?.channelKey,
          ))
            key: value,
      };
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'listing notification channels');
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// Deletes each channel of [replaced] whose replacement exists, and any
  /// `<key>_<digest>` copy awesome left of it; returns how many it deleted.
  ///
  /// Only once pushes for it go to the replacement (`AlertVolumes.mirror`):
  /// until then, the old channel is the one a push for it plays on. And never
  /// to be created again — which the channel lists see to
  /// ([NotificationChannels.androidChannelsReplacing]). A start interrupted
  /// before this leaves both, and the next start deletes it.
  ///
  /// awesome's copy goes too because it would answer for the deleted channel:
  /// awesome looks a key up by any id that starts `<key>_`
  /// (`ChannelManager.getAndroidChannel`).
  Future<int> retireReplaced(Map<String, ChannelAudioUsage?> replaced) async {
    if (!_isAndroid || replaced.isEmpty) return 0;
    try {
      final existing = await _list();
      final moved = [
        for (final key in replaced.keys)
          if (existing.contains(
            NotificationChannels.replacementOf(key)?.channelKey,
          ))
            key,
      ];
      final doomed = [
        for (final id in existing)
          if (moved.any((key) => id == key || _isHashedCopy(id, key))) id,
      ];
      if (doomed.isEmpty) return 0;
      final deleted =
          await _channel.invokeMethod<int>('delete', {'ids': doomed}) ?? 0;
      for (final key in moved) {
        if (!existing.contains(key)) continue;
        final replacement = NotificationChannels.replacementOf(key)!;
        Log.info(
          'notifications: moved $key from the '
          '${replaced[key]?.name ?? 'unknown'} volume to '
          '${replacement.channelKey} on the '
          '${usageOf(replacement)!.name} volume',
        );
      }
      return deleted;
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'deleting replaced notification channels');
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// awesome's other spelling of [key]: `<key>_<32 hex digits>`, the MD5 of
  /// the channel model (`RetiredChannels` sweeps the same form).
  static bool _isHashedCopy(String id, String key) =>
      id.length == key.length + 33 &&
      id.startsWith('${key}_') &&
      RegExp(r'^[0-9a-f]{32}$').hasMatch(id.substring(key.length + 1));

  Future<Set<String>> _list() async =>
      (await _channel.invokeListMethod<String>('list') ?? const <String>[])
          .toSet();

  /// The channels of [catalogue] whose entry in [actual] — `AudioAttributes`
  /// usages keyed by channel id — differs from [usageOf], in either direction.
  ///
  /// A channel missing from [actual] (it does not exist, or its stream cannot
  /// be read), a silent catalogue channel, and a usage no DPIP build creates
  /// are all left out: none of them is a volume this app put in the wrong
  /// place.
  static List<ChannelUsageMismatch> mismatchesAmong(
    Iterable<NotificationChannel> catalogue,
    Map<String, int> actual,
  ) => [
    for (final channel in catalogue)
      if ((
            usageOf(channel),
            switch (actual[channel.channelKey]) {
              final int usage => ChannelAudioUsage.fromAndroid(usage),
              null => null,
            },
          )
          case (final expected?, final current?) when current != expected)
        ChannelUsageMismatch(
          key: channel.channelKey!,
          actual: current,
          expected: expected,
        ),
  ];

  /// The catalogue channel [channel] replaces, when it is a replacement.
  static String? _replaces(NotificationChannel channel) {
    final key = channel.channelKey;
    if (key == null) return null;
    final logical = NotificationChannels.logicalKeyOf(key);
    return NotificationChannels.replacementOf(logical)?.channelKey == key
        ? logical
        : null;
  }

  /// Everything awesome's `setAndroidChannel` reads from the model, so the
  /// native side can build the same channel — plus the audio usage, which
  /// awesome does not take from it, and for a replacement the channel whose
  /// settings it takes over.
  static Map<String, Object?> _payload(NotificationChannel channel) {
    final usage = usageOf(channel);
    return {
      'id': channel.channelKey,
      'name': channel.channelName,
      if (channel.channelDescription != null)
        'description': channel.channelDescription,
      // awesome's importance enum is declared in Android's IMPORTANCE_* order,
      // so the index is the constant the native side expects.
      'importance': channel.importance?.index ?? 3,
      if (channel.channelGroupKey != null) 'group': channel.channelGroupKey,
      'playSound': usage != null,
      if (usage != null) 'usage': usage.android,
      if (usage != null && channel.soundSource != null)
        'sound': channel.soundSource!.replaceAll('resource://raw/', ''),
      'enableVibration': channel.enableVibration ?? true,
      if (channel.vibrationPattern != null)
        'vibrationPattern': channel.vibrationPattern,
      'enableLights': channel.enableLights ?? true,
      if (channel.ledColor != null) 'ledColor': channel.ledColor!.toARGB32(),
      'bypassDnd': channel.criticalAlerts ?? false,
      'showBadge': channel.channelShowBadge ?? false,
      'replaces': ?_replaces(channel),
    };
  }
}
