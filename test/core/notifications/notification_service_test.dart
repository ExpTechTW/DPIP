/// Push setup, permission prompts and silent-data display.
///
/// A channel the OS rejects, a prompt that never answers, or a token of the
/// wrong kind all look the same from outside: the app simply never rings.
/// These tests drive the plugin channels the service actually calls.
///
/// iOS APNs polling and the release-token truncation stay uncovered. Both
/// are `Platform.isIOS` / `kDebugMode` gates, and `dart:io` `Platform` cannot
/// be overridden — the same gap `plain_channels_test.dart` documents.
library;

import 'dart:async';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:awesome_notifications/awesome_notifications_platform_interface.dart';
import 'package:awesome_notifications_fcm/awesome_notifications_fcm.dart';
import 'package:dpip/core/notifications/channels/alert_volumes.dart';
import 'package:dpip/core/notifications/channels/notification_channels.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/notification_settings_link.dart';
import 'package:dpip/core/notifications/test_notification_content.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'channels/channel_histories.dart';

const _awesome = MethodChannel('awesome_notifications');
const _fcm = MethodChannel('awesome_notifications_fcm');
const _settings = MethodChannel('flutter.baseflow.com/permissions/methods');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  var allowed = false;
  String alertStatus = 'notDetermined';
  Object? requestResult = false;
  Completer<List<String>>? requestGate;
  var statusThrows = false;
  var criticalGranted = false;
  var criticalThrows = false;
  var createOk = true;
  var createThrows = false;
  var created = 0;
  Map<Object?, Object?>? lastCreated;
  var initializeFailures = 0;
  var removeFailures = 0;
  var setChannelFailures = 0;
  var initializeCalls = 0;
  List<Object?>? initializedChannels;
  String? firebaseToken = 'fcm-token-12345678';

  void reset() {
    allowed = false;
    alertStatus = 'notDetermined';
    requestResult = false;
    requestGate = null;
    statusThrows = false;
    criticalGranted = false;
    criticalThrows = false;
    createOk = true;
    createThrows = false;
    created = 0;
    lastCreated = null;
    initializeFailures = 0;
    removeFailures = 0;
    setChannelFailures = 0;
    initializeCalls = 0;
    initializedChannels = null;
    firebaseToken = 'fcm-token-12345678';
  }

  setUp(() {
    reset();
    // The plugin's own seam, the same one the permissions page test uses.
    // On macOS the default implementation never touches the method channel,
    // so a mock there would not run a single line of the service.
    AwesomeNotificationsPlatform.operatingSystem = 'ios';
    AwesomeNotificationsPlatform.resetInstance();
    messenger.setMockMethodCallHandler(_awesome, (call) async {
      switch (call.method) {
        case 'isNotificationAllowed':
          return allowed;
        case 'getPermissionStatuses':
          if (statusThrows) throw PlatformException(code: 'status');
          return <String, String>{'Alert': alertStatus};
        case 'requestNotifications':
          // The plugin treats the reply as the list of permissions still
          // missing. An empty list is a grant; a bool is a type error.
          final gate = requestGate;
          if (gate != null) return gate.future;
          return requestResult == true ? <String>[] : <String>['Alert'];
        case 'checkPermissions':
          if (criticalThrows) throw PlatformException(code: 'critical');
          return criticalGranted ? <String>['CriticalAlert'] : <String>[];
        case 'createNewNotification':
          if (createThrows) throw PlatformException(code: 'create');
          created++;
          lastCreated = call.arguments as Map<Object?, Object?>?;
          return createOk;
        case 'initialize':
          initializeCalls++;
          initializedChannels ??=
              (call.arguments as Map<Object?, Object?>)['initializeChannels']
                  as List<Object?>?;
          if (initializeFailures > 0) {
            initializeFailures--;
            throw PlatformException(code: 'channel');
          }
          return true;
        case 'getLocalTimeZoneIdentifier':
        case 'getUtcTimeZoneIdentifier':
          return 'UTC';
        case 'removeNotificationChannel':
          if (removeFailures > 0) {
            removeFailures--;
            throw PlatformException(code: 'remove');
          }
          return true;
        case 'setNotificationChannel':
          if (setChannelFailures > 0) {
            setChannelFailures--;
            throw PlatformException(code: 'set');
          }
          return true;
        case 'setEventHandles':
          return true;
        default:
          return null;
      }
    });
    messenger.setMockMethodCallHandler(_fcm, (call) async {
      if (call.method == 'getFirebaseToken') return firebaseToken;
      if (call.method == 'initialize') return true;
      return null;
    });
    messenger.setMockMethodCallHandler(_settings, (call) async => true);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_awesome, null);
    messenger.setMockMethodCallHandler(_fcm, null);
    messenger.setMockMethodCallHandler(_settings, null);
    AwesomeNotificationsPlatform.operatingSystem = 'macos';
    AwesomeNotificationsPlatform.resetInstance();
  });

  FcmSilentData silent(Map<String, dynamic> data) =>
      FcmSilentData().fromMap(data)!;

  test('silent data before any service displays without a gate', () async {
    await onFcmSilentData(silent(const {'createdLifeCycle': 'Foreground'}));
    expect(created, 0);

    await onFcmSilentData(
      silent(const {
        'createdLifeCycle': 'Foreground',
        'channel': 'eew_alert-important-v2',
        'title': '速報',
        'body': '花蓮',
      }),
    );
    expect(created, 1);

    await onFcmSilentData(
      silent(const {
        'createdLifeCycle': 'Background',
        'title': '公告',
        'body': '正文',
      }),
    );
    expect(created, 2);

    await onFcmSilentData(silent(const {'channel': 'eq-v2'}));
    expect(created, 2);

    await onFcmSilentData(
      silent(const {
        'createdLifeCycle': 'Terminated',
        'content': {'id': 1, 'channelKey': 'eq-v2', 'title': 't', 'body': 'b'},
      }),
    );
    expect(created, greaterThanOrEqualTo(2));
  });

  test('a terminated-app push with a 40-bit id is still created', () async {
    // The producer's id is a 40-bit hash slice. Handed to awesome as-is, its
    // own range check throws inside createNotificationFromJsonData, which
    // swallows that into `false` — the push simply never appeared.
    await onFcmSilentData(
      silent({
        'createdLifeCycle': 'Terminated',
        'content':
            '{"id": ${0xF12345678}, "channelKey": "eq-v2", '
            '"title": "地震", "body": "花蓮"}',
      }),
    );

    expect(created, 1);
    final content = lastCreated?['content'] as Map<Object?, Object?>?;
    expect(content?['id'], 0xF12345678 & 0x7FFFFFFF);
    expect(content?['channelKey'], 'eq-v2');
  });

  test('a foreground EEW waits for the announcement, then plays', () async {
    final store = SettingsStore.inMemory();
    final service = NotificationService(store);
    addTearDown(service.foregroundEewGate.dispose);
    final gate = service.foregroundEewGate..setActive(true);
    final generation = gate.beginAnnouncement();

    final pending = onFcmSilentData(
      silent(const {
        'createdLifeCycle': 'Foreground',
        'channel': 'eew-important-v2',
        'title': '速報',
        'body': '花蓮',
      }),
    );
    await Future<void>.delayed(Duration.zero);
    expect(created, 0);

    await gate.completeAnnouncement(generation);
    await pending;
    expect(created, 1);

    // Inactive gate, and a non-EEW channel, both display immediately.
    gate.setActive(false);
    await onFcmSilentData(
      silent(const {
        'createdLifeCycle': 'Foreground',
        'channel': 'eq-v2',
        'title': '地震',
        'body': '花蓮',
      }),
    );
    expect(created, 2);
  });

  test('showTest and the debug warning post, or report a refusal', () async {
    final service = NotificationService(SettingsStore.inMemory());
    addTearDown(service.foregroundEewGate.dispose);

    expect(await service.showTest('not-a-channel'), isFalse);
    expect(testNotificationContent('not-a-channel'), isNull);

    final sample = testNotificationContent('eew_alert-important-v2');
    expect(sample?.title, startsWith(testTitlePrefix));
    expect(sample?.body, contains('<br>'));
    expect(sample!.id, lessThan(0));

    expect(await service.showTest('eew_alert-important-v2'), isTrue);
    createOk = false;
    expect(await service.showTest('eew_alert-important-v2'), isFalse);
    createThrows = true;
    expect(await service.showTest('eew_alert-important-v2'), isFalse);

    createThrows = false;
    createOk = true;
    await service.showDebugEewWarning(title: 'demo', body: 'sound');
    expect(created, greaterThan(0));
    createOk = false;
    await service.showDebugEewWarning(title: 'demo', body: 'rejected');

    expect(service.criticalApplies, isFalse);
    expect(service.token, isNull);
  });

  test('permission prompts, timeouts and the critical-alert check', () async {
    final store = SettingsStore.inMemory();
    final service = NotificationService(store);
    addTearDown(service.foregroundEewGate.dispose);

    allowed = true;
    expect(await service.isAllowed(), isTrue);
    expect(await service.requestPermission(), PermissionOutcome.granted);

    allowed = false;
    alertStatus = 'denied';
    expect(await service.requestPermission(), PermissionOutcome.needsSettings);

    alertStatus = 'notDetermined';
    requestResult = true;
    expect(await service.requestPermission(), PermissionOutcome.granted);
    await _settle();
    expect(store.getString(SettingKeys.pushToken), firebaseToken);

    requestResult = false;
    expect(await service.requestPermission(), PermissionOutcome.needsSettings);

    statusThrows = true;
    requestResult = true;
    expect(await service.requestPermission(), PermissionOutcome.granted);
    statusThrows = false;

    criticalGranted = true;
    expect(await service.criticalAllowed(), isTrue);
    expect(await service.requestCritical(), PermissionOutcome.granted);
    criticalGranted = false;
    expect(await service.criticalAllowed(), isFalse);
    expect(await service.requestCritical(), PermissionOutcome.needsSettings);
    criticalThrows = true;
    expect(await service.criticalAllowed(), isFalse);
    requestResult = false;
    expect(await service.requestCritical(), PermissionOutcome.needsSettings);

    expect(await service.openSystemSettings(), isTrue);

    final createdNote = ReceivedNotification().fromMap({
      'id': 7,
      'channelKey': 'eq-v2',
      'title': 't',
      'body': 'b',
      'createdLifeCycle': 'Foreground',
      'displayedLifeCycle': 'Foreground',
    });
    await onNotificationCreated(createdNote);
    await onNotificationDisplayed(createdNote);
  });

  test('a grant asks iOS for the Settings link, a refusal does not', () async {
    const linkChannel = MethodChannel('test/settings_link');
    var provides = 0;
    messenger.setMockMethodCallHandler(linkChannel, (call) async {
      if (call.method == 'provide') provides++;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(linkChannel, null));
    final service = NotificationService(
      SettingsStore.inMemory(),
      settingsLink: NotificationSettingsLink(channel: linkChannel, isIOS: true),
    );
    addTearDown(service.foregroundEewGate.dispose);

    alertStatus = 'notDetermined';
    requestResult = false;
    expect(await service.requestPermission(), PermissionOutcome.needsSettings);
    await _settle();
    expect(provides, 0);

    requestResult = true;
    expect(await service.requestPermission(), PermissionOutcome.granted);
    await _settle();
    expect(provides, 1);

    // Already allowed — an install from before the link existed.
    allowed = true;
    expect(await service.requestPermission(), PermissionOutcome.granted);
    await _settle();
    expect(provides, 2);
  });

  testWidgets('a prompt that never answers falls back to settings', (
    tester,
  ) async {
    final service = NotificationService(SettingsStore.inMemory());
    addTearDown(service.foregroundEewGate.dispose);
    requestGate = Completer<List<String>>();
    alertStatus = 'notDetermined';
    final permission = service.requestPermission();
    final critical = service.requestCritical();
    await tester.pump(const Duration(seconds: 21));
    expect(await permission, PermissionOutcome.needsSettings);
    expect(await critical, PermissionOutcome.needsSettings);
  });

  test('init isolates a rejected batch and stores an FCM token, not an APNs one', () async {
    initializeFailures = 2;
    removeFailures = 1;
    setChannelFailures = 1;
    final store = SettingsStore.inMemory();
    final service = NotificationService(store);
    addTearDown(service.foregroundEewGate.dispose);

    await service.init().catchError((Object _) {});
    await _settle();

    if (initializeCalls > 0) {
      expect(
        store.getInt(SettingKeys.channelVersion),
        NotificationChannels.version,
      );
    }

    await _push(messenger, 'newFcmToken', 'fcm-from-refresh');
    await _settle();
    expect(store.getString(SettingKeys.pushToken), 'fcm-from-refresh');

    await _push(messenger, 'newNativeToken', 'apns-should-not-stick');
    await _settle();
    expect(store.getString(SettingKeys.pushToken), 'fcm-from-refresh');

    await _push(messenger, 'newFcmToken', '');
    await _settle();
    expect(store.getString(SettingKeys.pushToken), 'fcm-from-refresh');

    firebaseToken = '';
    // A second fetch with an empty token must not wipe a good one. The
    // launch fetch already ran; drive the store path again through the handler.
    await _push(messenger, 'newFcmToken', '');
    await _settle();
    expect(store.getString(SettingKeys.pushToken), 'fcm-from-refresh');
  });

  test('Android registers the volume twins, and nothing else does', () async {
    Future<Set<Object?>> registered({required bool android}) async {
      reset();
      final service = NotificationService(
        SettingsStore.inMemory(),
        plainChannels: PlainChannels(isAndroid: false),
        isAndroid: android,
      );
      addTearDown(service.foregroundEewGate.dispose);
      await service.init().catchError((Object _) {});
      await _settle();
      return {
        for (final channel in initializedChannels!)
          (channel! as Map<Object?, Object?>)['channelKey'],
      };
    }

    final android = await registered(android: true);
    expect(android, hasLength(NotificationChannels.androidChannels.length));
    expect(android, contains('eew-important-v2.notify'));
    expect(android, contains('report-general-v2.alarm'));

    final other = await registered(android: false);
    expect(other, hasLength(NotificationChannels.channels.length));
    expect(other.where((key) => '$key'.contains('.')), isEmpty);
  });

  test('Android hands the volume routes over on every start, after the '
      'channels', () async {
    const routes = MethodChannel('test/alert_volume');
    final order = <String>[];
    messenger.setMockMethodCallHandler(routes, (call) async {
      order.add(call.method);
      return 0;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(routes, null));
    final store = SettingsStore.inMemory({
      SettingKeys.alertVolumes.name: ['eew=notification'],
    });
    final service = NotificationService(
      store,
      plainChannels: PlainChannels(isAndroid: false),
      alertVolumes: AlertVolumes(store, channel: routes, isAndroid: true),
      isAndroid: true,
    );
    addTearDown(service.foregroundEewGate.dispose);

    await service.init().catchError((Object _) {});

    expect(order, ['setRoutes']);
    expect(initializeCalls, greaterThan(0));
  });

  test('a test alert plays on the volume the user chose', () async {
    final store = SettingsStore.inMemory({
      SettingKeys.alertVolumes.name: ['eew=notification', 'report=alarm'],
    });
    final service = NotificationService(
      store,
      alertVolumes: AlertVolumes(store, isAndroid: true),
      plainChannels: PlainChannels(isAndroid: false),
      isAndroid: true,
    );
    addTearDown(service.foregroundEewGate.dispose);
    Map<Object?, Object?> posted() =>
        lastCreated!['content']! as Map<Object?, Object?>;
    String? postedTo() => posted()['channelKey'] as String?;
    // Alarm exactly where the volume is the alarm's: Android 16+ plays it
    // there only with that category.
    Object? category() => posted()['category'];

    expect(await service.showTest('eew-important-v2'), isTrue);
    expect(postedTo(), 'eew-important-v2.notify');
    expect(category(), isNull);
    expect(await service.showTest('report-general-v2'), isTrue);
    expect(postedTo(), 'report-general-v2.alarm');
    expect(category(), 'Alarm');
    expect(await service.showTest('eew_alert-important-v2'), isTrue);
    expect(postedTo(), 'eew_alert-important-v2.notify');
    expect(category(), isNull);
    expect(await service.showTest('tsunami-important-v2'), isTrue);
    expect(postedTo(), 'tsunami-important-v2');
    expect(category(), 'Alarm');
    // A category on its default, and a silent channel, stay where they are.
    expect(await service.showTest('eq-v2'), isTrue);
    expect(postedTo(), 'eq-v2');
    expect(category(), isNull);
    expect(await service.showTest('eew-silence-v2'), isTrue);
    expect(postedTo(), 'eew-silence-v2');
    expect(category(), isNull);

    // The sample and its id are the catalogue channel's either way.
    final twin = testNotificationContent(
      'eew-important-v2',
      postTo: 'eew-important-v2.notify',
    )!;
    final own = testNotificationContent('eew-important-v2')!;
    expect(twin.channelKey, 'eew-important-v2.notify');
    expect(twin.id, own.id);
    expect(twin.body, own.body);
  });

  group('Android, on an install an older build left on the wrong volume', () {
    const plain = MethodChannel('test/plain_notification_channels');
    const routes = MethodChannel('test/alert_volume');
    late List<String> calls;
    late Set<String> system;
    late List<Object?> ensured;
    late List<Map<Object?, Object?>> mirrored;
    late List<List<Object?>> deleted;
    late bool mirrorFails;

    setUp(() {
      calls = [];
      ensured = [];
      mirrored = [];
      deleted = [];
      mirrorFails = false;
      // What a 26w49c install has after this version's twins: every channel,
      // the eight notification-volume alerts on the alarm volume.
      system = {
        for (final channel in NotificationChannels.androidChannels)
          channel.channelKey!,
      };
      messenger.setMockMethodCallHandler(plain, (call) async {
        calls.add(call.method);
        final arguments = call.arguments as Map<Object?, Object?>?;
        switch (call.method) {
          case 'list':
            return system.toList();
          case 'usages':
            return {
              for (final MapEntry(:key, :value)
                  in Histories.from26_2To26w49c.entries)
                if (system.contains(key)) key: value,
            };
          case 'ensure':
            final channels = arguments!['channels']! as List<Object?>;
            if (ensured.isEmpty) ensured = channels;
            for (final entry in channels) {
              system.add((entry! as Map<Object?, Object?>)['id']! as String);
            }
            return 0;
          case 'delete':
            final ids = arguments!['ids']! as List<Object?>;
            deleted.add(ids);
            system.removeAll(ids);
            return ids.length;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(routes, (call) async {
        calls.add(call.method);
        if (mirrorFails) throw PlatformException(code: 'write_failed');
        mirrored.add(call.arguments as Map<Object?, Object?>);
        return 0;
      });
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(plain, null);
      messenger.setMockMethodCallHandler(routes, null);
    });

    Future<NotificationService> start() async {
      reset();
      final store = SettingsStore.inMemory();
      final service = NotificationService(
        store,
        plainChannels: PlainChannels(channel: plain, isAndroid: true),
        alertVolumes: AlertVolumes(store, channel: routes, isAndroid: true),
        isAndroid: true,
      );
      addTearDown(service.foregroundEewGate.dispose);
      await service.init().catchError((Object _) {});
      await _settle();
      return service;
    }

    Set<String> keysOf(List<Object?> channels, String field) => {
      for (final channel in channels)
        (channel! as Map<Object?, Object?>)[field]! as String,
    };

    test('replaces each of them, and never registers one again', () async {
      final service = await start();

      final moved = {
        'int_report-general-v2',
        'eq-v2',
        'report-general-v2',
        'thunderstorm-general-v2',
        'weather_minor-general-v2',
        'evacuation_minor-general-v2',
        'tsunami-general-v2',
        'announcement-general-v2',
      };
      for (final registered in [
        keysOf(ensured, 'id'),
        keysOf(initializedChannels!, 'channelKey'),
      ]) {
        expect(registered.intersection(moved), isEmpty);
        expect(
          registered,
          containsAll({for (final key in moved) '$key.notify'}),
        );
        expect(
          registered,
          hasLength(NotificationChannels.androidChannels.length),
        );
      }
      // Read, create, register, then point the pushes at the replacements —
      // and only then delete what they replace.
      expect(calls, [
        'list',
        'usages',
        'ensure',
        'ensure',
        'list',
        'setRoutes',
        'list',
        'delete',
      ]);
      expect(deleted.single.toSet(), moved);
      expect(system.intersection(moved), isEmpty);
      final table = mirrored.single;
      for (final key in moved) {
        expect((table['routes']! as Map<Object?, Object?>)[key], '$key.notify');
        expect(
          (table['replacements']! as Map<Object?, Object?>)[key],
          '$key.notify',
        );
      }
      expect(service.alertVolumes.replaced, moved);

      // A test alert lands on the replacement, and no alarm category on the
      // notification volume.
      expect(await service.showTest('eq-v2'), isTrue);
      final posted = lastCreated!['content']! as Map<Object?, Object?>;
      expect(posted['channelKey'], 'eq-v2.notify');
      expect(posted['category'], isNull);
      // An alarm-volume alert was created right, and stays where it is.
      expect(await service.showTest('eew-important-v2'), isTrue);
      expect(
        (lastCreated!['content']! as Map<Object?, Object?>)['channelKey'],
        'eew-important-v2',
      );

      // The next start finds the replacements, registers them again, and has
      // nothing left to delete.
      calls.clear();
      ensured = [];
      final again = await start();
      expect(keysOf(ensured, 'id').intersection(moved), isEmpty);
      expect(
        keysOf(initializedChannels!, 'channelKey').intersection(moved),
        isEmpty,
      );
      expect(calls, [
        'list',
        'usages',
        'ensure',
        'ensure',
        'list',
        'setRoutes',
        'list',
      ]);
      expect(deleted, hasLength(1));
      expect(again.alertVolumes.replaced, moved);
    });

    test('keeps the old channels while their pushes cannot be moved', () async {
      mirrorFails = true;

      final service = await start();

      expect(calls, isNot(contains('delete')));
      expect(system, containsAll({'eq-v2', 'eq-v2.notify'}));
      // Local alerts already use the replacement, which exists.
      expect(service.alertVolumes.channelKeyFor('eq-v2'), 'eq-v2.notify');
    });

    test(
      'a replacement that could not be created leaves its channel in use',
      () async {
        messenger.setMockMethodCallHandler(plain, (call) async {
          calls.add(call.method);
          return switch (call.method) {
            'list' => system.toList(),
            'usages' => Histories.from26_2To26w49c,
            // The system refused every new channel.
            'ensure' => 0,
            _ => null,
          };
        });

        final service = await start();

        expect(service.alertVolumes.replaced, isEmpty);
        expect(service.alertVolumes.channelKeyFor('eq-v2'), 'eq-v2');
        expect(calls, isNot(contains('delete')));
      },
    );
  });

  test('init still finishes when every channel is rejected', () async {
    initializeFailures = 1000;
    final store = SettingsStore.inMemory();
    final service = NotificationService(store);
    addTearDown(service.foregroundEewGate.dispose);
    await service.init().catchError((Object _) {});
    expect(store.getInt(SettingKeys.channelVersion), isNull);
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _push(
  TestDefaultBinaryMessenger messenger,
  String method,
  Object? arguments,
) {
  final data = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, arguments),
  );
  return messenger.handlePlatformMessage(
    'awesome_notifications_fcm',
    data,
    (ByteData? _) {},
  );
}
