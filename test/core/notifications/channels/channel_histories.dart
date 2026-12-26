/// The volumes an Android install's alert channels were created with, by the
/// build that created them — shared by the tests of the replacement of a
/// channel an older build left on the wrong volume.
library;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';

/// What an install reports for every audible catalogue channel, by the build
/// that created its plain ids.
abstract final class Histories {
  /// Up to 26.1: awesome created them, every one on the notification volume
  /// (`ChannelManager.setAndroidChannel`).
  static Map<String, int> get upTo26_1 => {
    for (final channel in _audible)
      channel.channelKey!: ChannelAudioUsage.notification.android,
  };

  /// 26.2 to 26w49c: the first plain-channel mirror put every channel with a
  /// sound file of its own on the alarm volume. One with none kept Android's
  /// default attributes — the notification volume.
  static Map<String, int> get from26_2To26w49c => {
    for (final channel in _audible)
      channel.channelKey!: channel.soundSource == null
          ? ChannelAudioUsage.notification.android
          : ChannelAudioUsage.alarm.android,
  };

  /// 26w49d on: the catalogue decides.
  static Map<String, int> get from26w49d => {
    for (final channel in _audible)
      channel.channelKey!: PlainChannels.usageOf(channel)!.android,
  };

  static Iterable<NotificationChannel> get _audible => NotificationChannels
      .channels
      .where((channel) => PlainChannels.usageOf(channel) != null);

  /// Each history by name, oldest first.
  static Map<String, Map<String, int>> get all => {
    'up to 26.1': upTo26_1,
    '26.2 to 26w49c': from26_2To26w49c,
    '26w49d on': from26w49d,
  };
}
