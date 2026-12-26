/// The developer page is what gets pasted into a bug report. A version row
/// that never unlocks, or a clear that runs without a confirm, would either
/// hide the unlock-only experimental options or wipe the cache by accident.
library;

import 'package:dpip/core/settings/locale_config.dart';

import 'dart:io';

import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/notifications/push/live_activity_registration.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/storage/app_database.dart';
import 'package:dpip/features/settings/presentation/pages/developer_page.dart';
import 'package:dpip/shared/map/tiles/map_tile_cache.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';

import '../../../../core/storage/memory_db.dart';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const Size _tall = Size(500, 5000);

const _bg = MethodChannel('test/background_location');
const _device = MethodChannel('com.exptech.dpip/device_info');
const _package = MethodChannel('dev.fluttercommunity.plus/package_info');
const _storage = MethodChannel('com.exptech.dpip/storage_scan');
const _maplibre = MethodChannel('plugins.flutter.io/maplibre_gl');

class _FakePaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      Directory.systemTemp.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];

  setUp(() {
    calls.clear();
    PathProviderPlatform.instance = _FakePaths();
    PackageInfo.setMockInitialValues(
      appName: 'DPIP',
      packageName: 'com.exptech.dpip',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    messenger.setMockMethodCallHandler(_bg, (call) async {
      calls.add('bg:${call.method}');
      if (call.method == 'diagnostics') {
        return <String, Object?>{
          'enabled': true,
          'authorization': 'always',
          'armed': false,
          'blocked': 'permission',
          'spine': 'geofence',
          'hasToken': true,
          'wakeGeofence': 2,
        };
      }
      return null;
    });
    messenger.setMockMethodCallHandler(_device, (call) async {
      calls.add('device:${call.method}');
      return <String, Object?>{
        'manufacturer': 'Apple',
        'model': 'TestPhone',
        'osVersion': '26',
      };
    });
    messenger.setMockMethodCallHandler(_storage, (call) async {
      calls.add('storage:${call.method}');
      return null;
    });
    messenger.setMockMethodCallHandler(_maplibre, (call) async {
      calls.add('map:${call.method}');
      return null;
    });
    messenger.setMockMethodCallHandler(_package, (call) async {
      calls.add('pkg:${call.method}');
      return <String, Object?>{
        'appName': 'DPIP',
        'packageName': 'com.exptech.dpip',
        'version': '1.0.0',
        'buildNumber': '1',
      };
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_bg, null);
    messenger.setMockMethodCallHandler(_device, null);
    messenger.setMockMethodCallHandler(_package, null);
    messenger.setMockMethodCallHandler(_storage, null);
    messenger.setMockMethodCallHandler(_maplibre, null);
  });

  testWidgets('loads rows, unlocks on the tenth version tap, and confirms', (
    tester,
  ) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    PathProviderPlatform.instance = _FakePaths();
    final store = SettingsStore.inMemory();
    final experimental = ExperimentalSettings(store);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(_unlockApp(store, experimental));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Developer'), findsOneWidget);
    expect(find.text('TestPhone'), findsOneWidget);
    expect(find.text('Maintenance'), findsOneWidget);
    expect(find.byTooltip('Copy all'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.copy_all_outlined));
    await tester.pump();

    final version = find.text('Version');
    for (var i = 0; i < 9; i++) {
      await tester.tap(version);
      await tester.pump();
    }
    expect(experimental.unlocked, isFalse);
    expect(find.text(l10n.experimentalUnlockTapsLeft(1)), findsOneWidget);

    await tester.tap(version);
    await tester.pump();
    expect(experimental.unlocked, isTrue);
    expect(find.text(l10n.experimentalUnlockDone), findsOneWidget);

    await tester.tap(version);
    await tester.pump();
    expect(find.text(l10n.experimentalUnlockAlready), findsOneWidget);

    await tester.tap(find.text('Report location now'));
    await tester.pump();

    await tester.ensureVisible(find.text('Clear location track'));
    await tester.tap(find.text('Clear location track'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Cancel').last);
    await tester.pump();
    expect(experimental.unlocked, isTrue);

    await tester.ensureVisible(find.text('Clear cache'));
    await tester.tap(find.text('Clear cache'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cancel'), findsWidgets);
    await tester.tap(find.text('Cancel').last);
    await tester.pump();
    expect(find.text('Maintenance'), findsOneWidget);
  });

  // The rest of the page is English on purpose; these three are not, because
  // they describe the Experimental features page, which is localized.
  testWidgets('the unlock speaks the reader\'s language', (tester) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const locale = Locale('ja');
    final l10n = lookupAppLocalizations(locale);
    final store = SettingsStore.inMemory();
    final experimental = ExperimentalSettings(store);
    await tester.pumpWidget(_unlockApp(store, experimental, locale: locale));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final version = find.text('Version');
    await tester.tap(version);
    await tester.pump();
    expect(find.text(l10n.experimentalUnlockTapsLeft(9)), findsOneWidget);

    for (var i = 0; i < 9; i++) {
      await tester.tap(version);
      await tester.pump();
    }
    expect(experimental.unlocked, isTrue);
    expect(find.text(l10n.experimentalUnlockDone), findsOneWidget);

    await tester.tap(version);
    await tester.pump();
    expect(find.text(l10n.experimentalUnlockAlready), findsOneWidget);
  });

  testWidgets('confirming clears the cache and the location track', (
    tester,
  ) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = SettingsStore.inMemory();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => NotificationService(store)),
          Provider.value(value: const AppDatabase(durable: null, cache: null)),
          Provider(
            create: (_) => BackgroundLocationService(
              platform: 0,
              version: '1',
              channel: _bg,
            ),
          ),
          Provider<EtagCacheStore?>.value(value: null),
          Provider<NetworkUsageStore?>.value(value: null),
          Provider<MapTileCache?>.value(value: null),
          ..._noLiveActivities,
          ChangeNotifierProvider.value(value: ExperimentalSettings(store)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DeveloperPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.ensureVisible(find.text('Clear location track'));
    await tester.tap(find.text('Clear location track'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextButton, 'Clear location track'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Location track cleared'), findsOneWidget);
    expect(calls, contains('bg:clearTrack'));

    await tester.ensureVisible(find.text('Clear cache'));
    await tester.tap(find.text('Clear cache'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextButton, 'Clear cache'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Cache cleared'), findsOneWidget);
    expect(calls, contains('storage:clearSystemHttpCache'));
  });

  testWidgets('storage rows, the usage chart, and copy all', (tester) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final durable = openMemoryDb();
    final cacheDb = openMemoryDb();
    addTearDown(durable.close);
    addTearDown(cacheDb.close);
    await EtagCacheStore.createSchema(durable);
    await NetworkUsageStore.createSchema(durable);
    await durable.execute(
      'CREATE TABLE notes (id INTEGER PRIMARY KEY, body TEXT)',
    );
    await durable.execute("INSERT INTO notes (body) VALUES ('hello')");
    await cacheDb.execute('CREATE TABLE blobs (id INTEGER PRIMARY KEY)');
    await cacheDb.execute('INSERT INTO blobs (id) VALUES (1)');

    final store = SettingsStore.inMemory();
    final etag = EtagCacheStore(durable);
    final usage = NetworkUsageStore(durable);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => NotificationService(store)),
          Provider.value(
            value: AppDatabase(durable: durable, cache: cacheDb),
          ),
          Provider(
            create: (_) => BackgroundLocationService(
              platform: 0,
              version: '1',
              channel: _bg,
            ),
          ),
          Provider<EtagCacheStore?>.value(value: etag),
          Provider<NetworkUsageStore?>.value(value: usage),
          Provider<MapTileCache?>.value(value: MapTileCache(etag)),
          ..._noLiveActivities,
          ChangeNotifierProvider.value(value: ExperimentalSettings(store)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DeveloperPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('notes'), findsOneWidget);
    expect(find.text('blobs'), findsOneWidget);
    expect(
      find.text('No traffic recorded yet — use the app and come back.'),
      findsOneWidget,
    );

    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') return null;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.tap(find.byIcon(Icons.copy_all_outlined));
    await tester.pump();
    await tester.pump();
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });

  group('Live Activity rows', () {
    Widget page(LiveActivityAuthorization liveActivities) {
      final store = SettingsStore.inMemory();
      return MultiProvider(
        providers: [
          Provider(create: (_) => NotificationService(store)),
          Provider.value(value: const AppDatabase(durable: null, cache: null)),
          Provider(
            create: (_) => BackgroundLocationService(
              platform: 0,
              version: '1',
              channel: _bg,
            ),
          ),
          Provider<EtagCacheStore?>.value(value: null),
          Provider<NetworkUsageStore?>.value(value: null),
          Provider<MapTileCache?>.value(value: null),
          Provider<LiveActivityAuthorization>.value(value: liveActivities),
          Provider<LiveActivityRegistration?>.value(value: null),
          ChangeNotifierProvider.value(value: ExperimentalSettings(store)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DeveloperPage(),
        ),
      );
    }

    /// What the clipboard was last given.
    String? clipboard;

    setUp(() {
      clipboard = null;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
    });

    tearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    testWidgets(
      'iOS 18+: the switch, the token with its own copy button, the report; '
      'Copy all leaves the token out',
      (tester) async {
        tester.view.physicalSize = _tall;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          page(_LiveActivities(enabled: true, token: 'feedbeef01')),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        expect(find.text('Live Activity'), findsOneWidget);
        expect(find.text('Live Activities'), findsOneWidget);
        expect(find.text('on'), findsOneWidget);
        expect(find.text('Live Activity token'), findsOneWidget);
        expect(find.text('feedbeef01'), findsOneWidget);
        expect(find.text('Live Activity report'), findsOneWidget);
        expect(find.text('never'), findsWidgets);

        final tokenRow = find.ancestor(
          of: find.text('Live Activity token'),
          matching: find.byType(ListTile),
        );
        await tester.tap(
          find.descendant(of: tokenRow, matching: find.byTooltip('Copy')),
        );
        await tester.pump();
        expect(clipboard, 'feedbeef01');

        await tester.tap(find.byIcon(Icons.copy_all_outlined));
        await tester.pump();
        expect(clipboard, contains('[Live Activity]'));
        expect(clipboard, contains('Live Activities: on'));
        expect(clipboard, isNot(contains('feedbeef01')));
        expect(clipboard, isNot(contains('Live Activity token')));
      },
    );

    testWidgets('no token yet reads as a dash, with nothing to copy', (
      tester,
    ) async {
      tester.view.physicalSize = _tall;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(page(_LiveActivities(enabled: false)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('off'), findsOneWidget);
      final tokenRow = find.ancestor(
        of: find.text('Live Activity token'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: tokenRow, matching: find.text('—')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tokenRow, matching: find.byTooltip('Copy')),
        findsNothing,
      );
    });

    testWidgets(
      'below iOS 18, and off iOS, there is no Live Activity section',
      (tester) async {
        tester.view.physicalSize = _tall;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          page(_LiveActivities(enabled: null, token: 'feedbeef01')),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Live Activity token'), findsNothing);
        expect(find.text('feedbeef01'), findsNothing);

        await tester.pumpWidget(page(LiveActivityAuthorization()));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Live Activity token'), findsNothing);
      },
    );
  });

  testWidgets('a cache clear and a track clear that throw stay on the page', (
    tester,
  ) async {
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = openMemoryDb();
    addTearDown(db.close);
    await EtagCacheStore.createSchema(db);
    final store = SettingsStore.inMemory();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => NotificationService(store)),
          Provider.value(value: const AppDatabase(durable: null, cache: null)),
          Provider<BackgroundLocationService>.value(value: _ThrowingTrack()),
          Provider<EtagCacheStore?>.value(value: _ThrowingCache(db)),
          Provider<NetworkUsageStore?>.value(value: null),
          Provider<MapTileCache?>.value(value: null),
          ..._noLiveActivities,
          ChangeNotifierProvider.value(value: ExperimentalSettings(store)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DeveloperPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.ensureVisible(find.text('Clear location track'));
    await tester.tap(find.text('Clear location track'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextButton, 'Clear location track'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Location track cleared'), findsOneWidget);

    await tester.ensureVisible(find.text('Clear cache'));
    await tester.tap(find.text('Clear cache'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextButton, 'Clear cache'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Cache cleared'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// The host is not iOS: the real authorization reads null, so there is no
/// Live Activity section.
final _noLiveActivities = [
  Provider<LiveActivityAuthorization>.value(value: LiveActivityAuthorization()),
  Provider<LiveActivityRegistration?>.value(value: null),
];

/// The iOS 18+ answers, on the host.
class _LiveActivities extends LiveActivityAuthorization {
  _LiveActivities({required this.enabled, this.token});

  final bool? enabled;
  final String? token;

  @override
  bool get applies => true;

  @override
  Future<bool?> isEnabled() async => enabled;

  @override
  Future<String?> pushToStartToken() async => token;
}

class _ThrowingCache extends EtagCacheStore {
  _ThrowingCache(super.db);

  @override
  Future<void> clear() async {
    throw StateError('clear failed');
  }
}

class _ThrowingTrack extends BackgroundLocationService {
  _ThrowingTrack() : super(platform: 0, version: '1', channel: _bg);

  @override
  Future<void> clearTrack() async {
    throw StateError('track');
  }
}

/// The page with what its version row needs, in [locale] (the test default,
/// English, when null).
Widget _unlockApp(
  SettingsStore store,
  ExperimentalSettings experimental, {
  Locale? locale,
}) => MultiProvider(
  providers: [
    Provider(create: (_) => NotificationService(store)),
    Provider.value(value: const AppDatabase(durable: null, cache: null)),
    Provider(
      create: (_) =>
          BackgroundLocationService(platform: 0, version: '1', channel: _bg),
    ),
    Provider<EtagCacheStore?>.value(value: null),
    Provider<NetworkUsageStore?>.value(value: null),
    Provider<MapTileCache?>.value(value: null),
    ..._noLiveActivities,
    ChangeNotifierProvider.value(value: experimental),
  ],
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const DeveloperPage(),
  ),
);
