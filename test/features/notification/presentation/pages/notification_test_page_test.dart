/// The test page is supposed to ring a sample, not a live alert. A denied
/// grant that still enables the rows, or a failed post that stays silent,
/// would tell the user the phone will wake them when it will not.
library;

import 'dart:async';

import 'package:dpip/core/settings/locale_config.dart';
import 'package:awesome_notifications/awesome_notifications_platform_interface.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/earthquake/data/live_update_scenario_runner.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenario_player.dart';
import 'package:dpip/features/earthquake/domain/live_activity_scenarios.dart';
import 'package:dpip/features/notification/presentation/pages/notification_test_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const Size _tall = Size(400, 4000);

const _awesome = MethodChannel('awesome_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var allowed = false;
  bool? created;

  setUp(() {
    allowed = false;
    created = true;
    AwesomeNotificationsPlatform.operatingSystem = 'ios';
    AwesomeNotificationsPlatform.resetInstance();
    messenger.setMockMethodCallHandler(_awesome, (call) async {
      return switch (call.method) {
        'isNotificationAllowed' => allowed,
        'createNewNotification' => created,
        _ => null,
      };
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_awesome, null);
    AwesomeNotificationsPlatform.operatingSystem = 'macos';
    AwesomeNotificationsPlatform.resetInstance();
  });

  Future<void> pump(
    WidgetTester tester, {
    LiveActivityScenarioLauncher? launcher,
    Future<LiveActivityScenarioLauncher?>? resolving,
  }) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(
            create: (_) => NotificationService(SettingsStore.inMemory()),
          ),
          if (launcher != null)
            Provider<LiveActivityScenarioLauncher?>.value(value: launcher),
          // As Android provides it: resolved once the API level is known.
          if (resolving != null)
            FutureProvider<LiveActivityScenarioLauncher?>.value(
              value: resolving,
              initialData: null,
            ),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: KeyedSubtree(
            key: ValueKey(allowed),
            child: const NotificationTestPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a denied grant explains itself and disables every row', (
    tester,
  ) async {
    await pump(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    expect(find.text(l10n.notifyTestTitle), findsOneWidget);
    expect(find.text(l10n.notifyTestPermissionOff), findsOneWidget);
    expect(find.text(l10n.notifySectionEew), findsOneWidget);
    expect(find.text('緊急地震速報(重大)'), findsOneWidget);

    final tile = tester.widget<ListTile>(find.byType(ListTile).first);
    expect(tile.enabled, isFalse);

    await tester.tap(find.text(l10n.permissionOpenSettings));
    await tester.pumpAndSettle();
    expect(find.text(l10n.notifyTestPermissionOff), findsOneWidget);
  });

  testWidgets('an allowed grant fires a sample and reports a refusal', (
    tester,
  ) async {
    allowed = true;
    await pump(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    expect(find.text(l10n.notifyTestIntro), findsOneWidget);
    expect(find.text(l10n.notifySectionEarthquake), findsOneWidget);
    expect(find.text(l10n.notifySectionWeather), findsOneWidget);
    expect(find.text(l10n.notifySectionTsunami), findsOneWidget);
    expect(find.text(l10n.notifySectionOther), findsOneWidget);

    await tester.tap(find.byIcon(Icons.play_circle_outline).first);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    created = false;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.play_circle_outline).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l10n.notifyTestFailed), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_circle_outline), findsWidgets);
  });

  testWidgets('no Live Activity group where the platform has none', (
    tester,
  ) async {
    allowed = true;
    await pump(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    expect(find.text(l10n.notifyTestLiveActivityIos), findsNothing);
    expect(find.text(l10n.notifyTestLiveActivityAndroid), findsNothing);
    expect(find.text(l10n.notifyTestScenarioCwaReports), findsNothing);
  });

  testWidgets('iOS lists every scenario and plays one per tap', (tester) async {
    final launcher = _FakeLauncher(LiveActivityPlatform.ios);
    await pump(tester, launcher: launcher);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    expect(find.text(l10n.notifyTestLiveActivityIos), findsOneWidget);
    expect(find.text(l10n.notifyTestLiveActivityHint), findsOneWidget);
    for (final title in [
      l10n.notifyTestScenarioCwaReports,
      l10n.notifyTestScenarioCwaUpgrade,
      l10n.notifyTestScenarioTremPrecision,
      l10n.notifyTestScenarioTremLocalOverride,
      l10n.notifyTestScenarioTremNoSource,
      l10n.notifyTestScenarioTremFinal,
      l10n.notifyTestScenarioTremCancel,
      l10n.notifyTestScenarioTremTwoQuakes,
    ]) {
      expect(find.text(title), findsOneWidget);
    }

    // Not gated on the notification grant, which is off here.
    await tester.tap(find.text(l10n.notifyTestScenarioTremFinal));
    await tester.pump();
    expect(launcher.played.single, LiveActivityScenarioId.tremFinal);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // One at a time.
    await tester.tap(find.text(l10n.notifyTestScenarioCwaReports));
    await tester.pump();
    expect(launcher.played, hasLength(1));

    launcher.finish(LiveActivityPlayResult.played);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(l10n.notifyTestFailed), findsNothing);

    await tester.tap(find.text(l10n.notifyTestScenarioTremCancel));
    await tester.pump();
    launcher.finish(LiveActivityPlayResult.failed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l10n.notifyTestFailed), findsOneWidget);

    // A start refused because the app had gone to the background says so,
    // not just that it failed.
    await tester.ensureVisible(find.text(l10n.notifyTestScenarioTremTwoQuakes));
    await tester.tap(find.text(l10n.notifyTestScenarioTremTwoQuakes));
    await tester.pump();
    expect(launcher.played.last, LiveActivityScenarioId.tremTwoQuakes);
    launcher.finish(LiveActivityPlayResult.notInForeground);
    // The earlier message makes way first.
    await tester.pumpAndSettle();
    expect(find.text(l10n.notifyTestLiveActivityBackground), findsOneWidget);
    expect(find.text(l10n.notifyTestFailed), findsNothing);
  });

  testWidgets('Android names the group Live Update', (tester) async {
    await pump(tester, launcher: _FakeLauncher(LiveActivityPlatform.android));
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    expect(find.text(l10n.notifyTestLiveActivityAndroid), findsOneWidget);
    expect(find.text(l10n.notifyTestLiveActivityIos), findsNothing);
    // Where to look is the status bar, not the Lock Screen.
    expect(find.text(l10n.notifyTestLiveUpdateHint), findsOneWidget);
    expect(find.text(l10n.notifyTestLiveActivityHint), findsNothing);
  });

  group('Android shows the group only where it can ever play', () {
    Future<LiveActivityScenarioLauncher?> at(int sdkInt) =>
        liveUpdateScenarioLauncher(
          sdkInt: () async => sdkInt,
          create: () => _FakeLauncher(LiveActivityPlatform.android),
        );

    testWidgets('hidden on Android 15 (API 35)', (tester) async {
      await pump(tester, resolving: at(35));
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(find.text(l10n.notifyTestLiveActivityAndroid), findsNothing);
      expect(find.text(l10n.notifyTestLiveUpdateHint), findsNothing);
      expect(find.text(l10n.notifyTestScenarioCwaReports), findsNothing);
    });

    testWidgets('shown on Android 16 (API 36), once the level is known', (
      tester,
    ) async {
      final level = Completer<int?>();
      await pump(
        tester,
        resolving: liveUpdateScenarioLauncher(
          sdkInt: () => level.future,
          create: () => _FakeLauncher(LiveActivityPlatform.android),
        ),
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n.notifyTestLiveActivityAndroid), findsNothing);

      level.complete(36);
      await tester.pumpAndSettle();
      expect(find.text(l10n.notifyTestLiveActivityAndroid), findsOneWidget);
      expect(find.text(l10n.notifyTestScenarioCwaReports), findsOneWidget);
    });

    testWidgets('the other rows stay where they were when it appears', (
      tester,
    ) async {
      final level = Completer<int?>();
      await pump(
        tester,
        resolving: liveUpdateScenarioLauncher(
          sdkInt: () => level.future,
          create: () => _FakeLauncher(LiveActivityPlatform.android),
        ),
      );
      final before = tester.getTopLeft(find.byType(ListTile).first);

      level.complete(36);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(ListTile).first), before);
    });
  });
}

final class _FakeLauncher implements LiveActivityScenarioLauncher {
  _FakeLauncher(this.platform);

  @override
  final LiveActivityPlatform platform;

  final played = <LiveActivityScenarioId>[];
  Completer<LiveActivityPlayResult>? _playing;

  void finish(LiveActivityPlayResult played) => _playing?.complete(played);

  @override
  Future<LiveActivityPlayResult> play(LiveActivityScenario scenario) {
    played.add(scenario.id);
    return (_playing = Completer<LiveActivityPlayResult>()).future;
  }

  @override
  Future<void> stop() async {}
}
