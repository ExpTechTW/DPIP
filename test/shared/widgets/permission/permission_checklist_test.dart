import 'dart:async';

import 'package:awesome_notifications/awesome_notifications_platform_interface.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/notifications/channels/urgent_notification_settings.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/permission/permission_checklist.dart';
import 'package:dpip/shared/widgets/permission/permission_row.dart';
import 'package:dpip/shared/widgets/permission/urgent_notification_section.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:provider/provider.dart';

Widget _wrap(Widget child, {TextScaler? textScaler}) => MaterialApp(
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  builder: textScaler == null
      ? null
      : (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

UrgentNotificationChannelStatus _channel(
  String id,
  UrgentNotificationChannelState state,
) => UrgentNotificationChannelStatus(
  requestedId: id,
  channelId: id,
  name: id,
  state: state,
);

Widget _urgentSection(List<UrgentNotificationChannelStatus> channels) =>
    UrgentNotificationSection(
      status: UrgentNotificationStatus(
        channelSettingsSupported: true,
        channels: channels,
      ),
      title: 'Major alerts in Do Not Disturb',
      description: 'Choose which channels may interrupt.',
      loadingChannelId: null,
      unchangedChannelId: null,
      blocked: false,
      onOpen: (_) async {},
    );

void main() {
  testWidgets('loading state is visible and disables its action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PermissionRow(
          icon: Icons.location_on_outlined,
          title: 'Location',
          description: 'Used for local alerts',
          granted: false,
          loading: true,
          onGrant: () async {},
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('returning without a grant shows actionable feedback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PermissionRow(
          icon: Icons.notifications_outlined,
          title: 'Notifications',
          description: 'Used for alerts',
          granted: false,
          settingsAction: true,
          feedback: PermissionRowFeedback.stillNeeded,
          onGrant: () async {},
        ),
      ),
    );

    expect(
      find.text(
        'Still needs attention. Check the highlighted option in Settings.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('a channel still under Do Not Disturb marks the closed header', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        _urgentSection([
          _channel('tsunami', UrgentNotificationChannelState.bypasses),
          _channel('eew', UrgentNotificationChannelState.doesNotBypass),
        ]),
      ),
    );

    // The row saying so is inside the collapsed section, so the dot on the
    // header is the only thing the user has to go on.
    expect(find.text('Follows Do Not Disturb'), findsNothing);
    expect(find.byType(Badge), findsOneWidget);
    // The header tile merges its parts into one node, so the dot's label is
    // read out with the title rather than on its own.
    expect(
      find.bySemanticsLabel(RegExp('Permissions need attention')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('every channel allowed leaves the header unmarked', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        _urgentSection([
          _channel('tsunami', UrgentNotificationChannelState.bypasses),
          _channel('eew', UrgentNotificationChannelState.bypasses),
        ]),
      ),
    );

    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('long guidance remains usable on a narrow large-text display', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        PermissionRow(
          icon: Icons.factory_outlined,
          title: 'Manufacturer background manager',
          description:
              'Allow automatic startup and background activity for DPIP.',
          granted: false,
          advisory: true,
          settingsAction: true,
          feedback: PermissionRowFeedback.verifyManually,
          onGrant: () async {},
        ),
        textScaler: const TextScaler.linear(2),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('a settled preference drops its settings action', (tester) async {
    await tester.pumpWidget(
      _wrap(
        PermissionRow(
          icon: Icons.notifications_active_outlined,
          title: 'Major EEW',
          description: 'Allowed during Do Not Disturb',
          granted: true,
          settingsAction: true,
          onGrant: () async {},
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Open Settings'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  group('PermissionChecklist', () {
    const awesome = MethodChannel('awesome_notifications');
    const settingsChannel = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    late GeolocatorPlatform original;
    late _ChecklistGeo geo;
    var allowed = false;
    var alertStatus = 'notDetermined';
    Object? requestResult = false;
    Completer<List<String>>? requestGate;
    var settingsOpened = true;
    var settingsCalls = <String>[];

    setUp(() {
      AwesomeNotificationsPlatform.operatingSystem = 'ios';
      AwesomeNotificationsPlatform.resetInstance();
      original = GeolocatorPlatform.instance;
      geo = _ChecklistGeo();
      GeolocatorPlatform.instance = geo;
      allowed = false;
      alertStatus = 'notDetermined';
      requestResult = false;
      requestGate = null;
      settingsOpened = true;
      settingsCalls = <String>[];
      messenger.setMockMethodCallHandler(awesome, (call) async {
        return switch (call.method) {
          'isNotificationAllowed' => allowed,
          'getPermissionStatuses' => {'Alert': alertStatus},
          'requestNotifications' =>
            requestGate?.future ??
                (requestResult == true ? <String>[] : <String>['Alert']),
          'checkPermissions' => <String>[],
          _ => null,
        };
      });
      messenger.setMockMethodCallHandler(settingsChannel, (call) async {
        settingsCalls.add(call.method);
        if (!settingsOpened) return false;
        return true;
      });
    });

    tearDown(() {
      GeolocatorPlatform.instance = original;
      messenger.setMockMethodCallHandler(awesome, null);
      messenger.setMockMethodCallHandler(settingsChannel, null);
      AwesomeNotificationsPlatform.operatingSystem = 'macos';
      AwesomeNotificationsPlatform.resetInstance();
    });

    Widget host({
      ValueChanged<PermissionState>? onChanged,
      ph.PermissionStatus alwaysAnswer = ph.PermissionStatus.permanentlyDenied,
      LiveActivityAuthorization? liveActivities,
      bool showLiveActivities = false,
    }) {
      final notifications = NotificationService(SettingsStore.inMemory());
      final location = LocationService(
        const TownDirectory({}),
        requestAlways: () async {
          if (alwaysAnswer == ph.PermissionStatus.granted) {
            geo.permission = LocationPermission.always;
          }
          return alwaysAnswer;
        },
      );
      return MultiProvider(
        providers: [
          Provider.value(value: notifications),
          Provider.value(value: location),
          ChangeNotifierProvider(
            create: (_) => PermissionHealth(
              location: location,
              notifications: notifications,
              liveActivities: liveActivities,
            ),
          ),
        ],
        child: _wrap(
          PermissionChecklist(
            onChanged: onChanged,
            showLiveActivities: showLiveActivities,
          ),
        ),
      );
    }

    testWidgets('a grant in flight blocks the other rows', (tester) async {
      requestGate = Completer<List<String>>();
      var changes = 0;
      await tester.pumpWidget(host(onChanged: (_) => changes++));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('Background location'), findsOneWidget);
      expect(changes, greaterThan(0));

      await tester.tap(find.text('Grant').first);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final buttons = tester.widgetList<FilledButton>(
        find.byType(FilledButton),
      );
      expect(buttons.last.onPressed, isNull);

      requestGate!.complete(<String>[]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
      'a decided denial explains settings, and coming back rechecks',
      (tester) async {
        tester.view.physicalSize = const Size(400, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        alertStatus = 'denied';
        await tester.pumpWidget(host());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('Grant').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Grant it in Settings'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Grant it in Settings'), findsNothing);

        await tester.tap(find.text('Grant').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Open Settings'));
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsWidgets);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Notifications'), findsOneWidget);

        settingsOpened = false;
        await tester.tap(find.text('Grant').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Open Settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.text(
            'Still needs attention. Check the highlighted option in Settings.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('granting location reveals the background request', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      alertStatus = 'denied';
      geo.permission = LocationPermission.denied;
      geo.afterRequest = LocationPermission.whileInUse;
      await tester.pumpWidget(host());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Grant').at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Grant'), findsWidgets);

      geo.afterRequest = LocationPermission.whileInUse;
      await tester.tap(find.text('Grant').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Grant it in Settings'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('an in-app Always grant needs no trip to Settings', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      geo.permission = LocationPermission.whileInUse;
      await tester.pumpWidget(host(alwaysAnswer: ph.PermissionStatus.granted));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Grant').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Grant it in Settings'), findsNothing);
      expect(geo.permission, LocationPermission.always);
    });

    group('Live Activities', () {
      Finder row() => find.ancestor(
        of: find.text('Live Activities'),
        matching: find.byType(PermissionRow),
      );

      Finder inRow(Finder finder) =>
          find.descendant(of: row(), matching: finder);

      Future<void> settle(WidgetTester tester) async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      void tall(WidgetTester tester) {
        tester.view.physicalSize = const Size(400, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      }

      testWidgets('are left out unless the host asks for them', (tester) async {
        // Onboarding's checklist: the switch exists and is even off, and the
        // row still stays out — that list is for what decides delivery.
        await tester.pumpWidget(
          host(liveActivities: _ChecklistLiveActivities(false)),
        );
        await settle(tester);

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('Live Activities'), findsNothing);
      });

      testWidgets('are left out where they do not apply', (tester) async {
        // Android and iOS 17 and earlier, where the read answers null.
        await tester.pumpWidget(
          host(
            liveActivities: _ChecklistLiveActivities(null),
            showLiveActivities: true,
          ),
        );
        await settle(tester);

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('Live Activities'), findsNothing);
      });

      testWidgets('on shows a tick and nothing to do', (tester) async {
        tall(tester);
        await tester.pumpWidget(
          host(
            liveActivities: _ChecklistLiveActivities(true),
            showLiveActivities: true,
          ),
        );
        await settle(tester);

        expect(row(), findsOneWidget);
        expect(inRow(find.byIcon(Icons.check_circle)), findsOneWidget);
        expect(inRow(find.text('Open Settings')), findsNothing);
      });

      testWidgets('off offers Settings, and coming back rechecks', (
        tester,
      ) async {
        tall(tester);
        final switchState = _ChecklistLiveActivities(false);
        await tester.pumpWidget(
          host(liveActivities: switchState, showLiveActivities: true),
        );
        await settle(tester);

        expect(inRow(find.byIcon(Icons.check_circle)), findsNothing);
        await tester.tap(inRow(find.text('Open Settings')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // iOS cannot open the switch itself; the copy says where it lands.
        expect(find.text('Turn it on in Settings'), findsOneWidget);
        expect(
          find.text(
            'iOS can’t open this switch directly. Settings opens on DPIP’s '
            'page; turn on “Live Activities” there.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(FilledButton, 'Open Settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(settingsCalls, contains('openAppSettings'));

        switchState.enabled = true;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await settle(tester);

        expect(inRow(find.byIcon(Icons.check_circle)), findsOneWidget);
        expect(inRow(find.text('Open Settings')), findsNothing);
        expect(
          find.text(
            'Still needs attention. Check the highlighted option in Settings.',
          ),
          findsNothing,
        );
      });

      testWidgets('coming back with it still off says so', (tester) async {
        tall(tester);
        await tester.pumpWidget(
          host(
            liveActivities: _ChecklistLiveActivities(false),
            showLiveActivities: true,
          ),
        );
        await settle(tester);

        await tester.tap(inRow(find.text('Open Settings')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.widgetWithText(FilledButton, 'Open Settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await settle(tester);

        expect(
          inRow(
            find.text(
              'Still needs attention. Check the highlighted option in '
              'Settings.',
            ),
          ),
          findsOneWidget,
        );
        expect(inRow(find.text('Open Settings')), findsOneWidget);
      });

      testWidgets('on offers the way off, and coming back off is no failure', (
        tester,
      ) async {
        tall(tester);
        final switchState = _ChecklistLiveActivities(true);
        await tester.pumpWidget(
          host(liveActivities: switchState, showLiveActivities: true),
        );
        await settle(tester);

        expect(inRow(find.byIcon(Icons.check_circle)), findsOneWidget);
        await tester.tap(inRow(find.text('Turn off')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Turn it off in Settings'), findsOneWidget);
        expect(
          find.text(
            'iOS can’t open this switch directly. Settings opens on DPIP’s '
            'page; turn off “Live Activities” there.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(FilledButton, 'Open Settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(settingsCalls, contains('openAppSettings'));

        switchState.enabled = false;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await settle(tester);

        // Now off: the row offers the way back on, and does not scold.
        expect(inRow(find.byIcon(Icons.check_circle)), findsNothing);
        expect(inRow(find.text('Turn off')), findsNothing);
        expect(inRow(find.text('Open Settings')), findsOneWidget);
        expect(
          find.text(
            'Still needs attention. Check the highlighted option in Settings.',
          ),
          findsNothing,
        );
      });
    });

    group('Android Live Update', () {
      Finder row() => find.ancestor(
        of: find.text('Live Update'),
        matching: find.byType(PermissionRow),
      );

      Finder inRow(Finder finder) =>
          find.descendant(of: row(), matching: finder);

      Future<void> settle(WidgetTester tester) async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      testWidgets('a row of its own, off the badge and out of onboarding', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(400, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final switchState = _ChecklistLiveActivities(
          false,
          kind: LivePresentation.liveUpdate,
        );
        await tester.pumpWidget(host(liveActivities: switchState));
        await settle(tester);
        expect(find.text('Live Update'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          host(liveActivities: switchState, showLiveActivities: true),
        );
        await settle(tester);
        expect(row(), findsOneWidget);
        expect(find.text('Live Activities'), findsNothing);

        await tester.tap(inRow(find.text('Open Settings')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text(
            'On the system settings page that opens next, allow DPIP to show '
            'the Live Update.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Open Settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(switchState.opened, 1);
        expect(settingsCalls, isNot(contains('openAppSettings')));

        // Allowed in Settings: ticked on the way back, with the way off.
        switchState.enabled = true;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await settle(tester);
        expect(inRow(find.byIcon(Icons.check_circle)), findsOneWidget);
        expect(inRow(find.text('Turn off')), findsOneWidget);
      });
    });
  });
}

/// The Live Activities switch as the platform would report it; null is a
/// device it does not apply to.
class _ChecklistLiveActivities extends LiveActivityAuthorization {
  _ChecklistLiveActivities(this.enabled, {this.kind});

  bool? enabled;
  final LivePresentation? kind;
  int opened = 0;

  @override
  LivePresentation? get presentation => kind;

  /// iOS's own route, unless this stands in for Android's.
  @override
  Future<bool> openSettings() async {
    if (kind != LivePresentation.liveUpdate) return super.openSettings();
    opened++;
    return true;
  }

  @override
  Future<bool?> isEnabled() async => enabled;
}

class _ChecklistGeo extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.denied;
  LocationPermission? afterRequest;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    final next = afterRequest;
    if (next != null) permission = next;
    return permission;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => Position(
    latitude: 0,
    longitude: 0,
    timestamp: DateTime.now(),
    accuracy: 1,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}
