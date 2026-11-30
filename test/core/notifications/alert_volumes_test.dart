/// The alert volume choice: what it is with nothing chosen, what a choice
/// sends each alert to, and that the native side — which moves the pushes —
/// is told every time.
///
/// No choice has to mean exactly what every alert played on before there was
/// a choice; that is the first thing pinned.
library;

import 'package:dpip/core/notifications/alert_volume_category.dart';
import 'package:dpip/core/notifications/alert_volumes.dart';
import 'package:dpip/core/notifications/notification_channels.dart';
import 'package:dpip/core/notifications/plain_channels.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const native = MethodChannel('test/alert_volume');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every route table handed to the native side, in order.
  late List<Map<Object?, Object?>> sent;

  setUp(() {
    sent = [];
    messenger.setMockMethodCallHandler(native, (call) async {
      expect(call.method, 'setRoutes');
      final routes =
          (call.arguments as Map<Object?, Object?>)['routes']!
              as Map<Object?, Object?>;
      sent.add(routes);
      return routes.length;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(native, null));

  AlertVolumes android([SettingsStore? store]) => AlertVolumes(
    store ?? SettingsStore.inMemory(),
    channel: native,
    isAndroid: true,
  );

  group('with nothing chosen', () {
    test('every alert goes to its own channel, as it always has', () {
      final volumes = android();
      for (final channel in NotificationChannels.channels) {
        final key = channel.channelKey!;
        expect(volumes.channelKeyFor(key), key, reason: key);
      }
      for (final category in AlertVolumeCategory.values) {
        expect(volumes.choiceOf(category), isNull);
      }
    });

    test('each category reports the volume it has today', () {
      expect(
        AlertVolumes.defaultOf(AlertVolumeCategory.eew),
        ChannelAudioUsage.alarm,
      );
      for (final category in [
        AlertVolumeCategory.monitor,
        AlertVolumeCategory.report,
        AlertVolumeCategory.intensity,
        AlertVolumeCategory.announcement,
      ]) {
        expect(
          AlertVolumes.defaultOf(category),
          ChannelAudioUsage.notification,
          reason: category.name,
        );
      }
      // The major one on the alarm volume, the general one not.
      for (final category in [
        AlertVolumeCategory.thunderstorm,
        AlertVolumeCategory.weatherAdvisory,
        AlertVolumeCategory.evacuation,
        AlertVolumeCategory.tsunami,
      ]) {
        expect(AlertVolumes.defaultOf(category), isNull, reason: category.name);
      }
    });

    test('the only routes send a twin back to its catalogue channel', () {
      final routes = android().routes;
      expect(routes, hasLength(NotificationChannels.volumeTwins.length));
      for (final MapEntry(:key, :value) in routes.entries) {
        expect(NotificationChannels.logicalKeyOf(key), value);
        expect(key, isNot(value));
      }
    });
  });

  group('a choice', () {
    test('moves the category, and only its audible channels', () async {
      final store = SettingsStore.inMemory();
      final volumes = android(store);
      var notified = 0;
      volumes.addListener(() => notified++);

      await volumes.choose(
        AlertVolumeCategory.eew,
        ChannelAudioUsage.notification,
      );

      expect(volumes.choiceOf(AlertVolumeCategory.eew), isNotNull);
      expect(notified, 1);
      expect(store.getStringList(SettingKeys.alertVolumes), [
        'eew=notification',
      ]);
      for (final key in AlertVolumeCategory.eew.channelKeys) {
        expect(volumes.channelKeyFor(key), '$key.notify');
        // A push naming the twin itself stays there.
        expect(volumes.channelKeyFor('$key.notify'), '$key.notify');
      }
      expect(volumes.channelKeyFor('eew-silence-v2'), 'eew-silence-v2');
      expect(volumes.channelKeyFor('report-general-v2'), 'report-general-v2');
      expect(volumes.channelKeyFor('mesh_message'), 'mesh_message');
    });

    test('is handed to the native side whole, every time', () async {
      final store = SettingsStore.inMemory();
      final volumes = android(store);

      await volumes.choose(AlertVolumeCategory.report, ChannelAudioUsage.alarm);
      expect(sent, hasLength(1));
      expect(sent.last['report-general-v2'], 'report-general-v2.alarm');
      expect(sent.last.containsKey('report-general-v2.alarm'), isFalse);
      // The other categories are in the table too, unmoved.
      expect(sent.last['eew-important-v2.notify'], 'eew-important-v2');
      expect(sent.last.containsKey('eew-important-v2'), isFalse);

      await volumes.choose(AlertVolumeCategory.report, null);
      expect(store.getStringList(SettingKeys.alertVolumes), isNull);
      expect(sent, hasLength(2));
      expect(sent.last.containsKey('report-general-v2'), isFalse);
      expect(sent.last['report-general-v2.alarm'], 'report-general-v2');
    });

    test(
      'on a mixed category moves both of its alerts to one volume',
      () async {
        final volumes = android();

        await volumes.choose(
          AlertVolumeCategory.tsunami,
          ChannelAudioUsage.alarm,
        );
        expect(
          volumes.channelKeyFor('tsunami-important-v2'),
          'tsunami-important-v2',
        );
        expect(
          volumes.channelKeyFor('tsunami-general-v2'),
          'tsunami-general-v2.alarm',
        );

        await volumes.choose(
          AlertVolumeCategory.tsunami,
          ChannelAudioUsage.notification,
        );
        expect(
          volumes.channelKeyFor('tsunami-important-v2'),
          'tsunami-important-v2.notify',
        );
        expect(
          volumes.channelKeyFor('tsunami-general-v2'),
          'tsunami-general-v2',
        );

        // And back to each alert's own.
        await volumes.choose(AlertVolumeCategory.tsunami, null);
        expect(volumes.choiceOf(AlertVolumeCategory.tsunami), isNull);
        expect(
          volumes.channelKeyFor('tsunami-important-v2'),
          'tsunami-important-v2',
        );
        expect(
          volumes.channelKeyFor('tsunami-general-v2'),
          'tsunami-general-v2',
        );
      },
    );

    test('of the default volume is no choice at all', () async {
      final store = SettingsStore.inMemory();
      final volumes = android(store);

      await volumes.choose(AlertVolumeCategory.eew, ChannelAudioUsage.alarm);

      expect(volumes.choiceOf(AlertVolumeCategory.eew), isNull);
      expect(store.getStringList(SettingKeys.alertVolumes), isNull);
      expect(sent, isEmpty, reason: 'nothing changed, nothing to send');
    });

    test(
      'survives a restart, and a stored entry it cannot read is skipped',
      () {
        final store = SettingsStore.inMemory({
          SettingKeys.alertVolumes.name: [
            'monitor=alarm',
            'eew=loud',
            'retired=alarm',
            'garbage',
            'a=b=c',
          ],
        });

        final volumes = android(store);

        expect(
          volumes.choiceOf(AlertVolumeCategory.monitor),
          ChannelAudioUsage.alarm,
        );
        expect(volumes.choiceOf(AlertVolumeCategory.eew), isNull);
        expect(volumes.channelKeyFor('eq-v2'), 'eq-v2.alarm');
      },
    );
  });

  group('off Android', () {
    test(
      'there is nothing to choose, and nothing reaches a platform',
      () async {
        final store = SettingsStore.inMemory({
          SettingKeys.alertVolumes.name: ['eew=notification'],
        });
        final volumes = AlertVolumes(store, channel: native, isAndroid: false);

        expect(volumes.applies, isFalse);
        expect(volumes.choiceOf(AlertVolumeCategory.eew), isNull);
        expect(volumes.channelKeyFor('eew-important-v2'), 'eew-important-v2');

        await volumes.choose(
          AlertVolumeCategory.report,
          ChannelAudioUsage.alarm,
        );
        await volumes.mirror();

        expect(sent, isEmpty);
        expect(store.getStringList(SettingKeys.alertVolumes), [
          'eew=notification',
        ]);
      },
    );
  });

  test('a native failure is logged, not thrown', () async {
    messenger.setMockMethodCallHandler(native, (call) async {
      throw PlatformException(code: 'write_failed');
    });
    await expectLater(android().mirror(), completes);

    messenger.setMockMethodCallHandler(native, null);
    await expectLater(android().mirror(), completes);
  });
}
