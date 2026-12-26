/// The replacement of a channel an older build created on the wrong volume:
/// which channels an install replaces, what is registered instead, and when
/// the old channel is deleted.
///
/// Android freezes a channel's volume when it is created, and answers a
/// deleted id created again with the deleted channel — so the only fix is a
/// new channel, and the old one must never be registered again. What is pinned
/// here is the Dart half, against each history a device can have; the native
/// half — that a replacement takes over the old channel's settings — is
/// `PlainChannelsChannelTest.kt`.
library;

import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/notifications/channels/retired_channels.dart';
import 'package:dpip/core/notifications/push/notification_tap.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'channel_histories.dart';

Set<String> _keysOn(ChannelAudioUsage usage) => {
  for (final channel in NotificationChannels.channels)
    if (PlainChannels.usageOf(channel) == usage && channel.soundSource != null)
      channel.channelKey!,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the replacement of a channel', () {
    test('is on the catalogue volume, named and keyed like a twin', () {
      for (final channel in NotificationChannels.channels) {
        final key = channel.channelKey!;
        final own = PlainChannels.usageOf(channel);
        final replacement = NotificationChannels.replacementOf(key);
        if (own == null) {
          expect(replacement, isNull, reason: key);
          continue;
        }
        expect(PlainChannels.usageOf(replacement!), own, reason: key);
        expect(
          replacement.channelKey,
          '$key${NotificationChannels.twinSuffix(own)}',
        );
        expect(replacement.soundSource, channel.soundSource, reason: key);
        expect(replacement.channelGroupKey, channel.channelGroupKey);
      }
      expect(
        NotificationChannels.replacementOf('eew-important-v2')!.channelName,
        '地震速報(重大)・鬧鐘音量',
      );
      expect(
        NotificationChannels.replacementOf('report-general-v2')!.channelName,
        '地震報告(一般)・通知音量',
      );
      // The mesh's message channel has no volume choice, and still one.
      expect(
        NotificationChannels.replacementOf('mesh_message')!.channelKey,
        'mesh_message.notify',
      );
    });

    test('never collides with a twin or any other channel', () {
      final keys = [
        for (final channel in NotificationChannels.androidChannels)
          channel.channelKey!,
        for (final channel in NotificationChannels.replacements)
          channel.channelKey!,
      ];
      expect(keys.toSet(), hasLength(keys.length));
      // 16 alert channels and the mesh's message channel.
      expect(NotificationChannels.replacements, hasLength(17));
    });

    test('stands for its catalogue channel everywhere an alert is keyed', () {
      expect(
        NotificationChannels.logicalKeyOf('eew-important-v2.alarm'),
        'eew-important-v2',
      );
      expect(
        NotificationChannels.logicalKeyOf('report-general-v2.notify'),
        'report-general-v2',
      );
      expect(
        NotificationChannels.byKey('eew-important-v2.alarm')?.channelName,
        '地震速報(重大)・鬧鐘音量',
      );
      expect(
        NotificationTap.fromData({'channel': 'eew_alert-important-v2.alarm'})
            .channelKey,
        'eew_alert-important-v2',
      );
    });

    test('is live: no sweep of retired channels deletes one', () {
      expect(
        RetiredChannels.retiredAmong([
          for (final channel in NotificationChannels.replacements)
            channel.channelKey!,
        ]),
        isEmpty,
      );
    });
  });

  group('which channels an install replaces', () {
    Map<String, ChannelAudioUsage?> replaced(
      Map<String, int> usages, {
      Set<String> existing = const {},
    }) => PlainChannels.replacedAmong(
      NotificationChannels.channels,
      existing: existing,
      usages: usages,
    );

    test('up to 26.1: every alarm-volume alert', () {
      final found = replaced(Histories.upTo26_1);

      expect(found.keys.toSet(), _keysOn(ChannelAudioUsage.alarm));
      expect(found, hasLength(8));
      expect(found.values.toSet(), {ChannelAudioUsage.notification});
    });

    test('26.2 to 26w49c: every notification-volume alert with a file', () {
      final found = replaced(Histories.from26_2To26w49c);

      expect(found.keys.toSet(), _keysOn(ChannelAudioUsage.notification));
      expect(found, hasLength(8));
      expect(found.values.toSet(), {ChannelAudioUsage.alarm});
      expect(found.containsKey('mesh_message'), isFalse);
    });

    test('26w49d on, and a fresh install: none', () {
      expect(replaced(Histories.from26w49d), isEmpty);
      expect(replaced(const {}), isEmpty);
    });

    test('a channel without a volume choice is replaced as readily', () {
      final found = replaced({
        ...Histories.from26w49d,
        'mesh_message': ChannelAudioUsage.alarm.android,
      });

      expect(found, {'mesh_message': ChannelAudioUsage.alarm});
    });

    test(
      'a replacement that exists keeps its channel replaced, gone or not',
      () {
        // An earlier start moved the two and deleted one of them; the other was
        // still there when that start ended.
        final usages = Histories.from26w49d
          ..remove('eew-important-v2')
          ..['eq-v2'] = ChannelAudioUsage.alarm.android;
        final found = replaced(
          usages,
          existing: {'eew-important-v2.alarm', 'eq-v2.notify', 'eq-v2'},
        );

        expect(found, {
          'eew-important-v2': null,
          'eq-v2': ChannelAudioUsage.alarm,
        });
      },
    );

    test('a twin is no replacement', () {
      // `eew-important-v2.notify` is its twin, on the other volume.
      expect(
        replaced(
          Histories.from26w49d,
          existing: {'eew-important-v2.notify', 'report-general-v2.alarm'},
        ),
        isEmpty,
      );
    });

    test('nothing it cannot judge: a missing channel is created fresh', () {
      final usages = Histories.upTo26_1..remove('eew-important-v2');

      expect(replaced(usages).containsKey('eew-important-v2'), isFalse);
    });
  });

  group('what an install registers', () {
    test('every replaced channel swapped for its replacement, in place', () {
      final registered = NotificationChannels.androidChannelsReplacing({
        'eew-important-v2',
        'eq-v2',
      });
      final keys = [for (final channel in registered) channel.channelKey!];

      expect(keys, isNot(contains('eew-important-v2')));
      expect(keys, isNot(contains('eq-v2')));
      expect(keys.indexOf('eew-important-v2.alarm'), 3);
      expect(keys, contains('eq-v2.notify'));
      // Its twin stays: the other volume is still a choice.
      expect(keys, contains('eew-important-v2.notify'));
      expect(keys, hasLength(NotificationChannels.androidChannels.length));
      expect(
        NotificationChannels.androidChannelsReplacing(const {}),
        same(NotificationChannels.androidChannels),
      );
    });

    test(
      'the mirror creates a replacement from the channel it replaces',
      () async {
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
          NotificationChannels.androidChannelsReplacing({
            'eew-important-v2',
            'report-general-v2',
          }),
          groups: NotificationChannels.groups,
        );

        final byId = <Object?, Map<Object?, Object?>>{
          for (final entry
              in (sent! as Map<Object?, Object?>)['channels']! as List<Object?>)
            if (entry case final Map<Object?, Object?> map) map['id']: map,
        };
        expect(byId.containsKey('eew-important-v2'), isFalse);
        expect(byId['eew-important-v2.alarm']!['usage'], 4); // USAGE_ALARM
        expect(byId['eew-important-v2.alarm']!['replaces'], 'eew-important-v2');
        expect(byId['eew-important-v2.alarm']!['sound'], 'eew');
        expect(byId['eew-important-v2.alarm']!['name'], '地震速報(重大)・鬧鐘音量');
        expect(byId['report-general-v2.notify']!['usage'], 5);
        expect(
          byId['report-general-v2.notify']!['replaces'],
          'report-general-v2',
        );
        // Nothing else claims to replace anything — a twin least of all.
        expect(
          byId['eew-important-v2.notify']!.containsKey('replaces'),
          isFalse,
        );
        expect(byId['eq-v2']!.containsKey('replaces'), isFalse);
      },
    );
  });

  group('the old channel', () {
    const native = MethodChannel('test/plain_notification_channels');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Set<String> system;
    late List<List<Object?>> deletes;

    setUp(() {
      deletes = [];
      messenger.setMockMethodCallHandler(native, (call) async {
        switch (call.method) {
          case 'list':
            return system.toList();
          case 'delete':
            final ids =
                (call.arguments as Map<Object?, Object?>)['ids']!
                    as List<Object?>;
            deletes.add(ids);
            system.removeAll(ids);
            return ids.length;
        }
        return null;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(native, null));

    PlainChannels plain() => PlainChannels(channel: native, isAndroid: true);

    test(
      'is deleted with awesome\'s copy of it, once its replacement exists',
      () async {
        system = {
          'eew-important-v2',
          'eew-important-v2_0123456789abcdef0123456789abcdef',
          'eew-important-v2.alarm',
          'eew-important-v2.notify',
          'eew-important-v2_notahash',
          'eq-v2',
        };

        final deleted = await plain().retireReplaced({
          'eew-important-v2': ChannelAudioUsage.notification,
        });

        expect(deleted, 2);
        expect(system, {
          'eew-important-v2.alarm',
          'eew-important-v2.notify',
          'eew-important-v2_notahash',
          'eq-v2',
        });
      },
    );

    test('stays while its replacement could not be created', () async {
      system = {'eew-important-v2', 'eq-v2', 'eq-v2.notify'};
      final replaced = {
        'eew-important-v2': ChannelAudioUsage.notification,
        'eq-v2': ChannelAudioUsage.alarm,
      };

      expect(await plain().replacementsPresent(replaced), {
        'eq-v2': ChannelAudioUsage.alarm,
      });
      expect(await plain().retireReplaced(replaced), 1);
      expect(system, {'eew-important-v2', 'eq-v2.notify'});
    });

    test(
      'an interrupted start is finished by the next one, and only once',
      () async {
        // The replacement was created, the old channel never deleted.
        system = {'eew-important-v2', 'eew-important-v2.alarm'};
        final replaced = PlainChannels.replacedAmong(
          NotificationChannels.channels,
          existing: system,
          usages: Histories.from26w49d,
        );
        expect(replaced, {'eew-important-v2': ChannelAudioUsage.alarm});

        expect(await plain().retireReplaced(replaced), 1);
        expect(system, {'eew-important-v2.alarm'});

        // And the start after that: nothing left to do, nothing asked.
        final again = PlainChannels.replacedAmong(
          NotificationChannels.channels,
          existing: system,
          usages: const {'eew-important-v2.alarm': 4},
        );
        expect(again, {'eew-important-v2': null});
        expect(await plain().retireReplaced(again), 0);
        expect(deletes, hasLength(1));
      },
    );

    test('nothing to delete asks nothing off Android', () async {
      system = {'eew-important-v2', 'eew-important-v2.alarm'};
      final offAndroid = PlainChannels(channel: native, isAndroid: false);

      expect(await offAndroid.retireReplaced({'eew-important-v2': null}), 0);
      expect(
        await offAndroid.replacementsPresent({'eew-important-v2': null}),
        isEmpty,
      );
      expect(system, hasLength(2));
    });
  });
}
