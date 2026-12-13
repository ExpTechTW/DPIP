/// Release-highlights pages: full-page Overview (both one-time update
/// interstitial before Home and replay from More → Version Notes) plus the
/// separated Technical Deep Dive page, verifying every authentic visual on
/// narrow 320px @ 1.4x screens with zero overflow.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/release_highlights_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/release_highlights/data/release_highlight_repository.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/pages/release_highlights_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<ReleaseHighlightsStore> _pumpPage(
  WidgetTester tester, {
  bool interstitial = false,
}) async {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.4;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final store = ReleaseHighlightsStore(SettingsStore.inMemory());
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => ReleaseHighlightsPage(interstitial: interstitial),
      ),
      GoRoute(
        path: AppRoutes.homePath,
        name: AppRoutes.home,
        builder: (_, _) => const Scaffold(body: Text('home-reached')),
      ),
      GoRoute(
        path: AppRoutes.versionNotesPath,
        name: AppRoutes.versionNotes,
        builder: (_, _) => const SizedBox.shrink(),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ReleaseHighlightRepository>.value(
          value: const ReleaseHighlightRepositoryImpl(),
        ),
        ChangeNotifierProvider<ReleaseHighlightsStore>.value(value: store),
      ],
      child: MaterialApp.router(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('replay mode names the cycle and keeps Overview separate', (
    tester,
  ) async {
    AppBuild.debugSet(label: '27w01a', code: 42, train: '27.1');
    addTearDown(() => AppBuild.debugSet(label: 'dev', code: 0));
    await _pumpPage(tester);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(ReleaseHighlightsPage)),
    );
    expect(find.text(l10n.releaseHighlightsTitle('27.x')), findsOneWidget);
    expect(find.text(l10n.releaseHighlightsTitle('27.1')), findsNothing);
    // Overview and Deep Dive are separated into distinct full pages, not tabs.
    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(AppBar), findsOneWidget);
  });

  testWidgets('flips through every Overview page and opens Deep Dive', (
    tester,
  ) async {
    await _pumpPage(tester);

    expect(
      find.byKey(const ValueKey('highlight-cover-normal')),
      findsOneWidget,
    );
    expect(find.text('1 / 9'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Step through all 8 authentic Overview pages on a narrow 320px @ 1.4x screen.
    const expectedIds = [
      'live_eew',
      'home_weather_ui',
      'events_v2',
      'report_share',
      'map_timeline',
      'ai_seismometer',
      'location_resilience',
      'efficiency',
    ];
    for (var i = 0; i < expectedIds.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('highlight-slide-${expectedIds[i]}')),
        findsOneWidget,
      );
      expect(find.text('${i + 2} / 9'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: expectedIds[i]);
    }

    // Final Overview page in replay mode offers Done + bridge into Deep Dive.
    expect(find.text('Done'), findsOneWidget);

    // Step back once to verify Previous works.
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('highlight-slide-location_resilience')),
      findsOneWidget,
    );

    // Open the separate Deep Dive page from the AppBar action.
    await tester.tap(find.widgetWithText(TextButton, 'Deep dive'));
    await tester.pumpAndSettle();
    expect(find.byType(ReleaseHighlightsDeepDivePage), findsOneWidget);
    expect(
      find.byKey(const ValueKey('highlight-cover-advanced')),
      findsOneWidget,
    );
    expect(find.text('1 / 8'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Step into the first technical deep-dive page.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('highlight-slide-live_activity_update')),
      findsOneWidget,
    );
    expect(find.text('API 37'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'interstitial mode hides AppBar back, marks seen, and enters Home',
    (tester) async {
      final store = await _pumpPage(tester, interstitial: true);

      // Full-page interstitial has no AppBar back navigation.
      expect(find.byType(AppBar), findsNothing);
      expect(store.isSeen, isFalse);

      // Step to the final page; CTA reads Get started rather than Done.
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Done'), findsNothing);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(store.isSeen, isTrue);
      expect(find.text('home-reached'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
