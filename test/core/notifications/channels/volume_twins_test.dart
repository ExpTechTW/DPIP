/// The volume twins: one more channel per audible alert channel, on the other
/// volume, so that Android can play an alert on either.
///
/// Android freezes a channel's volume at creation, so what is pinned here is
/// what every install will have for good: which channels get a twin, that the
/// twin is on the *other* volume and the catalogue channel keeps its own, and
/// that a twin is recognisable — by its key to the code, by its name to the
/// user in the system settings.
library;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/notifications/channels/alert_volume_category.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/notifications/channels/retired_channels.dart';
import 'package:dpip/core/notifications/push/notification_tap.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The catalogue channels a user hears: alerts with a sound, not the mesh
  /// channels the app raises itself and not the background service channel.
  final audibleAlerts = [
    for (final channel in NotificationChannels.channels)
      if (PlainChannels.usageOf(channel) != null &&
          channel.channelGroupKey != null &&
          channel.channelGroupKey != 'group_mesh')
        channel,
  ];

  group('which channels have a choice', () {
    test('the categories cover every audible alert channel exactly once', () {
      final covered = [
        for (final category in AlertVolumeCategory.values)
          ...category.channelKeys,
      ];
      expect(covered.toSet().length, covered.length, reason: 'no overlap');
      expect(covered.toSet(), {
        for (final channel in audibleAlerts) channel.channelKey!,
      });
      // Not vacuous: 16 channels across 9 categories.
      expect(covered, hasLength(16));
    });

    test(
      'a channel answers to its category, and only a catalogue key does',
      () {
        expect(
          AlertVolumeCategory.of('eew-important-v2'),
          AlertVolumeCategory.eew,
        );
        expect(
          AlertVolumeCategory.of('weather_minor-general-v2'),
          AlertVolumeCategory.weatherAdvisory,
        );
        expect(AlertVolumeCategory.of('eew-silence-v2'), isNull);
        expect(AlertVolumeCategory.of('mesh_message'), isNull);
        expect(AlertVolumeCategory.of('eew-important-v2.notify'), isNull);
      },
    );
  });

  group('the twin of each', () {
    test('is on the other volume, and the catalogue channel keeps its own', () {
      for (final channel in audibleAlerts) {
        final key = channel.channelKey!;
        final twin = NotificationChannels.twinOf(key);
        final own = PlainChannels.usageOf(channel)!;
        expect(twin, isNotNull, reason: key);
        expect(PlainChannels.usageOf(twin!), isNot(own), reason: key);
        expect(
          twin.channelKey,
          '$key${NotificationChannels.twinSuffix(PlainChannels.usageOf(twin)!)}',
        );
      }
      // The catalogue as it shipped: its alarm channels are still the eight
      // marked Alarm, so nothing an install has changes volume.
      expect(
        NotificationChannels.channels.where(
          (channel) =>
              PlainChannels.usageOf(channel) == ChannelAudioUsage.alarm,
        ),
        hasLength(8),
      );
    });

    test('says its volume in its name, and only the twin does', () {
      expect(
        NotificationChannels.twinOf('eew-important-v2')!.channelName,
        '地震速報(重大)・通知音量',
      );
      expect(
        NotificationChannels.twinOf('report-general-v2')!.channelName,
        '地震報告(一般)・鬧鐘音量',
      );
      for (final channel in NotificationChannels.channels) {
        expect(channel.channelName, isNot(contains('音量')));
      }
    });

    test('is the same channel in every other respect', () {
      for (final channel in audibleAlerts) {
        final twin = NotificationChannels.twinOf(channel.channelKey!)!;
        expect(twin.channelGroupKey, channel.channelGroupKey);
        expect(twin.channelDescription, channel.channelDescription);
        expect(twin.importance, channel.importance);
        expect(twin.soundSource, channel.soundSource);
        expect(twin.vibrationPattern, channel.vibrationPattern);
        expect(twin.enableVibration, channel.enableVibration);
        expect(twin.ledColor, channel.ledColor);
        expect(twin.locked, channel.locked);
        expect(twin.playSound, isTrue);
      }
    });

    test('carries criticalAlerts exactly when it is on the alarm volume', () {
      for (final channel in NotificationChannels.androidChannels) {
        final usage = PlainChannels.usageOf(channel);
        if (usage == null) continue;
        expect(
          channel.criticalAlerts ?? false,
          usage == ChannelAudioUsage.alarm,
          reason: channel.channelKey,
        );
      }
      // So the test page does not promise a notification-volume EEW will
      // sound through silent mode.
      expect(
        NotificationChannels.behaviourOf(
          NotificationChannels.twinOf('eew_alert-important-v2')!,
        ),
        NotificationBehaviour.alerts,
      );
    });

    test('silent and self-raised channels have none', () {
      for (final key in [
        'eew_alert-silent-v2',
        'eew-silence-v2',
        'int_report-silence-v2',
        'report-silence-v2',
        'tsunami-silent-v2',
        'mesh_message',
        'mesh_node',
        'background',
      ]) {
        expect(NotificationChannels.twinOf(key), isNull, reason: key);
      }
    });
  });

  group('keys', () {
    test('a twin never shadows or collides with another channel', () {
      final keys = [
        for (final channel in NotificationChannels.androidChannels)
          channel.channelKey!,
      ];
      expect(keys.toSet().length, keys.length);
      for (final twin in NotificationChannels.volumeTwins) {
        // awesome falls back to any id starting `<key>_`.
        for (final channel in NotificationChannels.channels) {
          expect(
            twin.channelKey!.startsWith('${channel.channelKey}_'),
            isFalse,
          );
        }
      }
    });

    test('the Android set is the catalogue, then its twins', () {
      expect(NotificationChannels.androidChannels, [
        ...NotificationChannels.channels,
        ...NotificationChannels.volumeTwins,
      ]);
      expect(NotificationChannels.volumeTwins, hasLength(16));
      expect(
        NotificationChannels.byKey('tsunami-general-v2.alarm')?.channelName,
        '海嘯資訊(一般)・鬧鐘音量',
      );
      expect(NotificationChannels.byKey('nope'), isNull);
    });

    test('a twin stands for its catalogue channel, everything else itself', () {
      expect(
        NotificationChannels.logicalKeyOf('eew-important-v2.notify'),
        'eew-important-v2',
      );
      expect(NotificationChannels.logicalKeyOf('eq-v2.alarm'), 'eq-v2');
      expect(NotificationChannels.logicalKeyOf('eq-v2'), 'eq-v2');
      // Only real twins: an unknown suffix is not stripped.
      expect(NotificationChannels.logicalKeyOf('eq-v2.loud'), 'eq-v2.loud');
    });

    test('a twin is live, never swept as retired', () {
      expect(
        RetiredChannels.retiredAmong([
          for (final channel in NotificationChannels.volumeTwins)
            channel.channelKey!,
        ]),
        isEmpty,
      );
    });

    test('a tap on a twin routes as its catalogue channel', () {
      expect(
        NotificationTap.fromData(
          null,
          channelKey: 'eew_alert-important-v2.notify',
        ).channelKey,
        'eew_alert-important-v2',
      );
      expect(
        NotificationTap.fromData({'channel': 'report-general-v2.alarm'})
            .channelKey,
        'report-general-v2',
      );
    });
  });

  test('the mirror creates each twin on its own volume', () async {
    const native = MethodChannel('test/plain_notification_channels');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Object? sent;
    messenger.setMockMethodCallHandler(native, (call) async {
      sent = call.arguments;
      return 0;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));

    await PlainChannels(channel: native, isAndroid: true).ensure(
      NotificationChannels.androidChannels,
      groups: NotificationChannels.groups,
    );

    final byId = <Object?, Map<Object?, Object?>>{
      for (final entry
          in (sent! as Map<Object?, Object?>)['channels']! as List<Object?>)
        if (entry case final Map<Object?, Object?> map) map['id']: map,
    };
    expect(byId['eew-important-v2']!['usage'], 4); // USAGE_ALARM
    expect(byId['eew-important-v2.notify']!['usage'], 5); // USAGE_NOTIFICATION
    expect(byId['report-general-v2']!['usage'], 5);
    expect(byId['report-general-v2.alarm']!['usage'], 4);
    expect(byId['report-general-v2.alarm']!['sound'], 'report');
    expect(byId['report-general-v2.alarm']!['group'], 'group_eq');
    expect(byId, hasLength(NotificationChannels.androidChannels.length));
    // The twin goes on the default ringtone type awesome reads, too.
    expect(
      NotificationChannels.twinOf('eew-important-v2')!.defaultRingtoneType,
      DefaultRingtoneType.Notification,
    );
  });
}
