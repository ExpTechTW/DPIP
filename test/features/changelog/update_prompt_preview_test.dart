@Tags(['preview'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';
import 'package:dpip/features/changelog/presentation/widgets/update_prompt.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

/// Renders the update prompt the way a phone shows it — over a page, at a
/// 360 dp low-end Android width — in both themes and in the locales whose
/// labels run longest, so the layout can be *looked at* without a device.
///
/// `tool/dev/test.sh --run-skipped --tags preview
/// test/features/changelog/update_prompt_preview_test.dart`
/// → `build/update_prompt_preview/`.
///
/// The test binding draws every glyph as a box unless real fonts are loaded,
/// so this loads Roboto and the Material icons from the pinned SDK, and a
/// CJK/Thai fallback from the host when it has one (macOS ships Arial
/// Unicode). Without them it still renders, in boxes.
class _Store implements StoreUpdateRepository {
  const _Store();

  @override
  Future<Result<StoreUpdate?>> appStore({required String bundleId}) async =>
      Ok(StoreUpdate(version: '26.5', releasedAt: DateTime.utc(2026)));

  @override
  Future<Result<StoreUpdate?>> playStore() async =>
      const Ok(StoreUpdate(buildCode: 426001000));
}

class _GitHub implements ChangelogRepository {
  const _GitHub();

  @override
  Future<Result<List<ReleaseNote>>> releases({int page = 1}) async => Ok([
    ReleaseNote(
      tagName: 'v26.5',
      name: 'v26.5',
      body: '<!-- dpip-build: 426001000 -->',
      prerelease: false,
      publishedAt: DateTime.utc(2026, 11, 20),
      htmlUrl: 'https://github.com/ExpTechTW/DPIP/releases/tag/v26.5',
    ),
  ]);

  @override
  Future<Result<Uint8List>> avatarBytes(String login) async =>
      const Err(NetworkFailure('offline'));
}

const _fallback = 'PreviewFallback';

Future<void> _loadFonts() async {
  // flutter_tester runs from <sdk>/bin/cache/artifacts/engine/<host>/, and the
  // SDK's Material fonts sit beside the engine artifacts.
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  final material = '${artifacts.path}/material_fonts';
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    var found = false;
    for (final path in paths) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final bytes = file.readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      found = true;
    }
    if (found) await loader.load();
  }

  await load('Roboto', [
    for (final weight in ['Regular', 'Medium', 'Bold'])
      '$material/Roboto-$weight.ttf',
  ]);
  await load('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  await load(_fallback, [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
}

Future<void> _render(
  WidgetTester tester, {
  required String name,
  required Locale locale,
  required Brightness brightness,
  InstallSource source = InstallSource.appStore,
  double width = 360,
  double textScale = 1,
}) async {
  const dpr = 3.0;
  tester.view.physicalSize = Size(width * dpr, 780 * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 16 * dpr);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  PackageInfo.setMockInitialValues(
    appName: 'DPIP',
    packageName: 'com.exptech.dpip.dpip',
    version: '26.4',
    buildNumber: '1',
    buildSignature: '',
  );
  InstallSourceService.debugSet(source);
  addTearDown(() => InstallSourceService.debugSet(null));
  AppBuild.debugSet(label: '26.4', code: 426000900);

  final key = GlobalKey();
  final theme = ThemeData(
    useMaterial3: true,
    colorScheme: AppTheme.scheme(brightness),
    fontFamily: 'Roboto',
    fontFamilyFallback: const [_fallback],
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MultiProvider(
        providers: [
          Provider<SettingsStore>.value(value: SettingsStore.inMemory()),
          Provider<StoreUpdateRepository>.value(value: const _Store()),
          Provider<ChangelogRepository>.value(value: const _GitHub()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(title: const Text('DPIP')),
              body: const UpdatePrompt(),
            ),
          ),
        ),
      ),
    ),
  );
  // The app icon decodes off the fake clock.
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold));
    await precacheImage(const AssetImage('assets/DPIP.png'), context);
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('build/update_prompt_preview')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  for (final brightness in Brightness.values) {
    for (final (tag, locale) in [
      ('zh-TW', const Locale('zh', 'TW')),
      ('en', const Locale('en')),
      ('fil', const Locale('fil')),
    ]) {
      testWidgets('App Store, $tag, ${brightness.name}', (tester) async {
        await _render(
          tester,
          name: 'app_store_${tag}_${brightness.name}',
          locale: locale,
          brightness: brightness,
        );
      });
    }
  }

  testWidgets('Play, no version name, zh-TW', (tester) async {
    await _render(
      tester,
      name: 'play_zh-TW_light',
      locale: const Locale('zh', 'TW'),
      brightness: Brightness.light,
      source: InstallSource.playStore,
    );
  });

  testWidgets('GitHub sideload, th, dark', (tester) async {
    await _render(
      tester,
      name: 'github_th_dark',
      locale: const Locale('th'),
      brightness: Brightness.dark,
      source: InstallSource.github,
    );
  });

  testWidgets('narrow phone, large text, fil', (tester) async {
    await _render(
      tester,
      name: 'narrow_fil_large-text_light',
      locale: const Locale('fil'),
      brightness: Brightness.light,
      width: 320,
      textScale: 1.3,
    );
  });
}
