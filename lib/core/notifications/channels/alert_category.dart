/// The notification category an alert is posted with.
library;

import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';

/// The category an alert posted to [channelKey] needs: `Alarm` on an
/// alarm-volume channel on Android, and none anywhere else.
///
/// Android 16+ devices with the `android.app.restrict_audio_attributes_alarm`
/// flag play a notification on its channel's alarm volume only when its
/// category is `Notification.CATEGORY_ALARM`, and move every other one to the
/// notification volume (`NotificationChannelExtractor` in AOSP) — so without
/// it, an alert on the alarm volume plays on the notification volume there.
/// awesome would also make an `Alarm` notification insistent and uncleable;
/// the build removes that (`AwesomeAlarmFlagsPatch`, android/app/build.gradle.kts).
/// Pushes get the same category natively (`AlarmCategory.kt`).
///
/// The volume comes from the catalogue ([PlainChannels.usageOf]), twins
/// included. [android] defaults to the platform; iOS has no such rule and
/// keeps its notifications as they were.
NotificationCategory? alertCategoryFor(String channelKey, {bool? android}) {
  if (!(android ?? Platform.isAndroid)) return null;
  final channel = NotificationChannels.byKey(channelKey);
  if (channel == null) return null;
  return PlainChannels.usageOf(channel) == ChannelAudioUsage.alarm
      ? NotificationCategory.Alarm
      : null;
}
