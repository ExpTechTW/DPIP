/// The update prompt: that it appears, that it appears *once*, and that its
/// buttons lead where they say — on each of the three paths to it. The App
/// Store and Play answer for themselves and remember what they offered under
/// their own keys; a sideload asks GitHub and remembers under the old ones.
///
/// The once-per-version rule is the part worth pinning — it is enforced by a
/// persisted key written before the prompt is shown, which is easy to break
/// into a nag that returns on every launch.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/presentation/widgets/update_prompt.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _FakeStoreRepository implements StoreUpdateRepository {
  _FakeStoreRepository({this.available = true, this.minimumOs});
  final bool available;
  final String? minimumOs;

  /// How many times the store was asked.
  int calls = 0;

  @override
  Future<Result<StoreUpdate?>> appStore({required String bundleId}) async {
    calls++;
    return Ok(
      available
          ? StoreUpdate(
              version: '3.2.1',
              releasedAt: DateTime.utc(2020),
              minimumOsVersion: minimumOs,
            )
          : null,
    );
  }

  @override
  Future<Result<StoreUpdate?>> playStore() async {
    calls++;
    return Ok(available ? const StoreUpdate(buildCode: 1010) : null);
  }
}

class _FakeRepository implements ChangelogRepository {
  _FakeRepository(this.notes);

  final List<ReleaseNote> notes;

  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async => Ok(notes);

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async =>
      const Err(UnexpectedFailure('no network'));
}

/// A release advertises its ordinal in the note body, invisibly — see
/// `buildCodeOf`. Every build carries one now (CI stamps it, and the git hooks
/// write it for a debug build), so a release without one is never offered.
ReleaseNote _note(String tag, {required bool pre, int? build}) => ReleaseNote(
  tagName: tag,
  name: tag,
  body: build == null ? '' : '<!-- dpip-build: $build -->',
  prerelease: pre,
  publishedAt: DateTime.utc(2026, 1, 1),
  htmlUrl: 'https://github.com/ExpTechTW/DPIP/releases/tag/$tag',
);

/// What the running build claims to be, for the ordinal comparison.
const int _currentBuild = 1000;

final _releases = [
  _note('v3.2.1', pre: false, build: 1010),
  _note('v3.2.0', pre: false, build: 900),
  _note('v3.9.9', pre: true, build: 1005),
];

Future<SettingsStore> _pump(
  WidgetTester tester, {
  required String version,
  InstallSource source = InstallSource.appStore,
  SettingsStore? settings,
  ChangelogRepository? repository,
  StoreUpdateRepository? storeRepository,
  List<String>? visited,
}) async {
  PackageInfo.setMockInitialValues(
    appName: 'DPIP',
    packageName: 'com.exptech.dpip',
    version: version,
    buildNumber: '1',
    buildSignature: '',
  );
  InstallSourceService.debugSet(source);
  addTearDown(() => InstallSourceService.debugSet(null));

  final store = settings ?? SettingsStore.inMemory();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<SettingsStore>.value(value: store),
        Provider<StoreUpdateRepository>.value(
          value: storeRepository ?? _FakeStoreRepository(),
        ),
        Provider<ChangelogRepository>.value(
          value: repository ?? _FakeRepository(_releases),
        ),
      ],
      child: MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) =>
                  const Scaffold(body: Center(child: UpdatePrompt())),
              routes: [
                GoRoute(
                  path: 'changelog',
                  name: AppRoutes.changelog,
                  builder: (_, _) {
                    visited?.add(AppRoutes.changelog);
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

/// The prompt, however it is drawn.
final Finder _prompt = find.byType(AlertDialog);

/// What showing the prompt records on each path — and what it leaves alone,
/// because a store's keys and GitHub's are kept apart (see `SettingKeys`).
void _expectRecorded(SettingsStore settings, InstallSource source) {
  const reason = 'recorded when shown, not when acted on';
  final fromStore = source != InstallSource.github;
  expect(
    settings.getString(SettingKeys.storeUpdatePromptedVersion),
    source == InstallSource.appStore ? '3.2.1' : isNull,
    reason: reason,
  );
  expect(
    settings.getInt(SettingKeys.storeUpdatePromptedBuild),
    source == InstallSource.playStore ? 1010 : isNull,
    reason: reason,
  );
  expect(
    settings.getInt(SettingKeys.storeUpdatePromptedAtMs),
    fromStore ? isNotNull : isNull,
    reason: reason,
  );
  expect(
    settings.getString(SettingKeys.updatePromptedVersion),
    fromStore ? isNull : 'v3.2.1',
    reason: reason,
  );
  expect(
    settings.getInt(SettingKeys.updatePromptedBuild),
    fromStore ? isNull : 1010,
    reason: reason,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pin what the running build claims to be. Without this it is whatever the
  // git hooks wrote into build_info.g.dart for the checkout the suite happens
  // to run on — which is above every ordinal below, so nothing would ever be
  // offered and the failure would look like a broken prompt.
  setUp(() => AppBuild.debugSet(label: '3.2.0', code: _currentBuild));

  testWidgets('GitHub alone cannot trigger an App Store update', (
    tester,
  ) async {
    await _pump(
      tester,
      version: '3.2.0',
      storeRepository: _FakeStoreRepository(available: false),
    );
    expect(_prompt, findsNothing);
  });

  testWidgets('Play availability does not depend on GitHub notes', (
    tester,
  ) async {
    final settings = await _pump(
      tester,
      version: '3.2.0',
      source: InstallSource.playStore,
      repository: _ThrowingRepository(),
    );
    expect(_prompt, findsOneWidget);
    expect(settings.getInt(SettingKeys.storeUpdatePromptedBuild), 1010);
    expect(
      settings.getInt(SettingKeys.updatePromptedBuild),
      isNull,
      reason: 'the GitHub key belongs to the GitHub path',
    );
    await tester.tap(find.text('Skip this one'));
    await tester.pumpAndSettle();
    await _pump(
      tester,
      version: '3.2.0',
      source: InstallSource.playStore,
      settings: settings,
    );
    expect(_prompt, findsNothing);
  });

  // Before the store check, a store install was prompted from GitHub the
  // moment a release was tagged — before the store had it. That prompt's keys
  // must not hide the store's own first offer of the same release.
  for (final source in [InstallSource.appStore, InstallSource.playStore]) {
    testWidgets('a GitHub-era prompt does not hide the ${source.name} offer', (
      tester,
    ) async {
      final settings = await _pump(
        tester,
        version: '3.2.0',
        source: source,
        settings: SettingsStore.inMemory({
          SettingKeys.updatePromptedVersion.name: 'v3.2.1',
          SettingKeys.updatePromptedBuild.name: 1010,
        }),
      );
      expect(_prompt, findsOneWidget);
      expect(settings.getString(SettingKeys.updatePromptedVersion), 'v3.2.1');
      expect(settings.getInt(SettingKeys.updatePromptedBuild), 1010);
    });
  }

  for (final (os, offered) in [('15.8', false), ('16.1', true)]) {
    testWidgets('a build needing iOS 16 is ${offered ? '' : 'not '}offered '
        'on iOS $os', (tester) async {
      const deviceInfo = MethodChannel('com.exptech.dpip/device_info');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        deviceInfo,
        (_) async => {'osVersion': os},
      );
      addTearDown(() => messenger.setMockMethodCallHandler(deviceInfo, null));
      await _pump(
        tester,
        version: '3.2.0',
        storeRepository: _FakeStoreRepository(minimumOs: '16.0'),
      );
      expect(_prompt, offered ? findsOneWidget : findsNothing);
    });
  }

  group('store rate limits', () {
    int ago(Duration age) =>
        DateTime.now().subtract(age).millisecondsSinceEpoch;

    for (final source in [InstallSource.appStore, InstallSource.playStore]) {
      testWidgets('${source.name}: asked at most every six hours', (
        tester,
      ) async {
        final store = _FakeStoreRepository(available: false);
        final settings = SettingsStore.inMemory();
        Future<void> launch() => _pump(
          tester,
          version: '3.2.0',
          source: source,
          settings: settings,
          storeRepository: store,
        );

        await launch();
        await launch();
        expect(store.calls, 1, reason: 'the second launch is within 6 h');

        await settings.setInt(
          SettingKeys.storeUpdateCheckedAtMs,
          ago(const Duration(hours: 6, minutes: 1)),
        );
        await launch();
        expect(store.calls, 2);
      });

      testWidgets('${source.name}: prompts at most every three days', (
        tester,
      ) async {
        final store = _FakeStoreRepository();
        final settings = SettingsStore.inMemory({
          SettingKeys.storeUpdatePromptedAtMs.name: ago(
            const Duration(days: 2, hours: 23),
          ),
        });
        Future<void> launch() => _pump(
          tester,
          version: '3.2.0',
          source: source,
          settings: settings,
          storeRepository: store,
        );

        await launch();
        expect(_prompt, findsNothing);
        expect(store.calls, 0, reason: 'held before the store is asked');

        final threeDaysAgo = ago(const Duration(days: 3, minutes: 1));
        await settings.setInt(
          SettingKeys.storeUpdatePromptedAtMs,
          threeDaysAgo,
        );
        await launch();
        expect(_prompt, findsOneWidget);
        expect(
          settings.getInt(SettingKeys.storeUpdatePromptedAtMs),
          greaterThan(threeDaysAgo),
          reason: 'the prompt restarts the three days',
        );
      });
    }

    testWidgets('GitHub installs are not rate-limited by the store stamps', (
      tester,
    ) async {
      await _pump(
        tester,
        version: '3.2.0',
        source: InstallSource.github,
        settings: SettingsStore.inMemory({
          SettingKeys.storeUpdatePromptedAtMs.name: ago(Duration.zero),
          SettingKeys.storeUpdateCheckedAtMs.name: ago(Duration.zero),
        }),
      );
      expect(_prompt, findsOneWidget);
    });
  });

  group('logs the store decision as the GitHub path does', () {
    Future<String> logged(Future<void> Function() body) async {
      final before = Log.talker.history.length;
      await body();
      return Log.talker.history
          .skip(before)
          .map((entry) => entry.generateTextMessage())
          .join('\n');
    }

    testWidgets('an App Store offer', (tester) async {
      final log = await logged(() => _pump(tester, version: '3.2.0'));
      expect(
        log,
        contains(
          'update check: current=3.2.0 build=1000 source=appStore offer=3.2.1',
        ),
      );
    });

    testWidgets('a Play offer, by version code', (tester) async {
      final log = await logged(
        () => _pump(tester, version: '3.2.0', source: InstallSource.playStore),
      );
      expect(log, contains('source=playStore offer=#1010'));
    });

    testWidgets('nothing, and why', (tester) async {
      AppBuild.debugSet(label: '3.2.1', code: 1010);
      final log = await logged(() => _pump(tester, version: '3.2.1'));
      expect(log, contains('source=appStore offer=none held=current'));
    });

    testWidgets('a check held back by the rate limit', (tester) async {
      final log = await logged(
        () => _pump(
          tester,
          version: '3.2.0',
          settings: SettingsStore.inMemory({
            SettingKeys.storeUpdateCheckedAtMs.name:
                DateTime.now().millisecondsSinceEpoch,
          }),
        ),
      );
      expect(log, contains('source=appStore offer=none held=checked'));
    });
  });

  // Everything a user meets holds on each path. Play names a version code,
  // never a version, so its prompt says so instead of naming one.
  for (final source in [
    InstallSource.appStore,
    InstallSource.playStore,
    InstallSource.github,
  ]) {
    group('${source.name}:', () {
      Future<SettingsStore> pump(
        WidgetTester tester, {
        SettingsStore? settings,
        ChangelogRepository? repository,
        StoreUpdateRepository? storeRepository,
        List<String>? visited,
        String version = '3.2.0',
      }) => _pump(
        tester,
        version: version,
        source: source,
        settings: settings,
        repository: repository,
        storeRepository: storeRepository,
        visited: visited,
      );

      testWidgets('names the update and offers all three ways out', (
        tester,
      ) async {
        await pump(tester);
        expect(find.text('Update available'), findsOneWidget);
        expect(
          find.text(
            source == InstallSource.playStore
                ? 'A new update is available in the store.'
                : 'Version v3.2.1 is out.',
          ),
          findsOneWidget,
        );
        expect(find.text('Skip this one'), findsOneWidget);
        expect(find.text('View changes'), findsOneWidget);
        // The update button names its destination, which follows the
        // installer.
        expect(
          find.text(switch (source) {
            InstallSource.appStore => 'App Store',
            InstallSource.playStore => 'Play Store',
            _ => 'Download',
          }),
          findsOneWidget,
        );
      });

      testWidgets('offers a build once, however the prompt ended', (
        tester,
      ) async {
        final settings = await pump(tester);
        _expectRecorded(settings, source);
        await tester.tap(find.text('Skip this one'));
        await tester.pumpAndSettle();
        expect(_prompt, findsNothing);

        // A fresh launch with the same state must stay silent. The store's
        // rate limits are cleared first, so what keeps it quiet is the
        // prompted key itself.
        await settings.remove(SettingKeys.storeUpdatePromptedAtMs);
        await settings.remove(SettingKeys.storeUpdateCheckedAtMs);
        await pump(tester, settings: settings);
        expect(_prompt, findsNothing);
      });

      testWidgets('"View changes" opens the changelog', (tester) async {
        final visited = <String>[];
        await pump(tester, visited: visited);
        await tester.tap(find.text('View changes'));
        await tester.pumpAndSettle();
        expect(visited, [AppRoutes.changelog]);
      });

      testWidgets('dismissing it is not an update and not a changelog', (
        tester,
      ) async {
        final visited = <String>[];
        await pump(tester, visited: visited);
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
        expect(_prompt, findsNothing);
        expect(visited, isEmpty);
      });

      testWidgets('says nothing when the build is already current', (
        tester,
      ) async {
        // Current by *ordinal* where there is one, which is what decides now
        // — the version string cannot, because a snapshot named for a later
        // week legitimately precedes the release it led to.
        AppBuild.debugSet(label: '3.2.1', code: 1010);
        await pump(tester, version: '3.2.1');
        expect(_prompt, findsNothing);
      });

      testWidgets('a failed check is silent, not an error', (tester) async {
        await pump(
          tester,
          repository: _FailingRepository(),
          storeRepository: _FailingStore(),
        );
        expect(_prompt, findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a check that throws is swallowed the same way', (
        tester,
      ) async {
        await pump(
          tester,
          repository: _ThrowingRepository(),
          storeRepository: _ThrowingStore(),
        );
        expect(_prompt, findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('keeps phone-width actions in two intentional rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(371, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, version: '3.2.0');

    final skip = tester.getRect(find.text('Skip this one'));
    final changes = tester.getRect(find.text('View changes'));
    final store = tester.getRect(
      find.widgetWithText(FilledButton, 'App Store'),
    );
    expect(skip.center.dy, changes.center.dy);
    expect(store.top, greaterThan(skip.bottom));
    expect(store.width, greaterThan(skip.width + changes.width));
  });

  testWidgets('TestFlight delegates update notifications to TestFlight', (
    tester,
  ) async {
    await _pump(
      tester,
      version: '3.9.9',
      source: InstallSource.testFlight,
      repository: _FakeRepository([
        _note('v3.9.91', pre: true, build: 1020),
        ..._releases,
      ]),
    );

    expect(_prompt, findsNothing);
    expect(find.text('TestFlight'), findsNothing);
    expect(find.text('App Store'), findsNothing);
  });

  testWidgets('a tag without a v is still spoken as a version', (tester) async {
    await _pump(
      tester,
      version: '3.2.0',
      source: InstallSource.github,
      repository: _FakeRepository([_note('3.2.2', pre: false, build: 1030)]),
    );
    expect(find.text('Version v3.2.2 is out.'), findsOneWidget);
  });

  testWidgets('Play Store and sideload builds name their own button', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await _pump(tester, version: '3.2.0', source: InstallSource.playStore);
    expect(find.text(l10n.updateOpenPlayStore), findsOneWidget);

    await _pump(tester, version: '3.2.0', source: InstallSource.github);
    expect(find.text(l10n.updateDownload), findsOneWidget);

    await _pump(tester, version: '3.2.0', source: InstallSource.unknown);
    expect(find.text(l10n.updateDownload), findsOneWidget);

    await _pump(tester, version: '3.2.0', source: InstallSource.development);
    expect(find.text(l10n.updateDownload), findsOneWidget);
  });

  testWidgets('a store the OS will not open is logged, not thrown', (
    tester,
  ) async {
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _DecliningLauncher();
    addTearDown(() => UrlLauncherPlatform.instance = previous);

    await _pump(tester, version: '3.2.0', source: InstallSource.github);
    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a store open that throws is logged, not thrown', (tester) async {
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _ThrowingLauncher();
    addTearDown(() => UrlLauncherPlatform.instance = previous);

    await _pump(tester, version: '3.2.0', source: InstallSource.playStore);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.updateOpenPlayStore));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _ThrowingRepository implements ChangelogRepository {
  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async {
    throw StateError('changelog down');
  }

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async =>
      const Err(UnexpectedFailure('no network'));
}

class _DecliningLauncher extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async => false;
}

class _ThrowingLauncher extends _DecliningLauncher {
  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    throw StateError('no browser');
  }
}

class _FailingRepository implements ChangelogRepository {
  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async =>
      const Err(NetworkFailure('offline'));

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async =>
      const Err(NetworkFailure('offline'));
}

class _FailingStore implements StoreUpdateRepository {
  @override
  Future<Result<StoreUpdate?>> appStore({required String bundleId}) async =>
      const Err(NetworkFailure('offline'));

  @override
  Future<Result<StoreUpdate?>> playStore() async =>
      const Err(NetworkFailure('offline'));
}

class _ThrowingStore implements StoreUpdateRepository {
  @override
  Future<Result<StoreUpdate?>> appStore({required String bundleId}) async =>
      throw StateError('store down');

  @override
  Future<Result<StoreUpdate?>> playStore() async =>
      throw StateError('store down');
}
