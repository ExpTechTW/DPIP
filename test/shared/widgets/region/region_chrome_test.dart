/// The region bar, the pager, and the swipe area are three views of one
/// [RegionStore]. A swipe that does not move the store, or a badge that
/// shows a code instead of the town name, leaves Home and Events naming
/// different places.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/settings/home_area.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/region/region_bar.dart';
import 'package:dpip/shared/widgets/region/region_label.dart';
import 'package:dpip/shared/widgets/region/region_pager.dart';
import 'package:dpip/shared/widgets/region/region_swipe_area.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _directory = TownDirectory({
  '6300100': Town(
    code: '6300100',
    city: '臺北',
    town: '中正',
    lat: 25,
    lng: 121,
    cityLevel: '市',
    townLevel: '區',
  ),
});

Widget _app(RegionStore store, Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme,
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      Provider<TownDirectory>.value(value: _directory),
    ],
    child: Scaffold(body: child),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('labels come from the directory, not from a stored name', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(
      regionAreaLabel(l10n, _directory, const NationwideArea()),
      l10n.regionNationwide,
    );
    expect(
      regionAreaLabel(l10n, _directory, const CurrentArea(null)),
      l10n.regionCurrent,
    );
    expect(
      regionAreaLabel(l10n, _directory, const SavedArea('6300100')),
      '中正區',
    );
    expect(
      regionAreaLabel(l10n, _directory, const SavedArea('missing')),
      'missing',
    );
  });

  testWidgets('a fast horizontal fling changes area; a slow one does not', (
    tester,
  ) async {
    final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
    await tester.pumpWidget(
      _app(store, const RegionSwipeArea(child: SizedBox.expand())),
    );
    // Launch selects 所在地, the slot after 全國.
    expect(store.selectedIndex, 1);

    await tester.fling(
      find.byType(RegionSwipeArea),
      const Offset(-400, 0),
      800,
    );
    expect(store.selectedIndex, 2);

    await tester.fling(find.byType(RegionSwipeArea), const Offset(20, 0), 50);
    expect(store.selectedIndex, 2);

    await tester.fling(find.byType(RegionSwipeArea), const Offset(400, 0), 800);
    expect(store.selectedIndex, 1);
  });

  testWidgets('the pager builds the selected area and follows the store', (
    tester,
  ) async {
    final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
    await tester.pumpWidget(
      _app(
        store,
        RegionPager(itemBuilder: (context, index) => Text('area $index')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('area 1'), findsOneWidget);

    store.select(2);
    await tester.pumpAndSettle();
    expect(find.text('area 2'), findsOneWidget);
  });

  testWidgets('the bar names each area and a tap selects it', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
    await tester.pumpWidget(
      _app(store, const RegionBar(blend: 0.4, dismiss: 0, skyIsLight: false)),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(tester.element(find.byType(RegionBar)));
    expect(find.text(l10n.regionNationwide), findsWidgets);
    expect(find.text('中正區'), findsWidgets);

    await tester.tap(find.text('中正區'));
    await tester.pumpAndSettle();
    expect(store.selectedIndex, 2);

    await tester.pumpWidget(
      _app(store, const RegionBar(blend: 1, dismiss: 0.8, skyIsLight: true)),
    );
    await tester.pumpAndSettle();
    final ignored = tester.widget<IgnorePointer>(
      find
          .descendant(
            of: find.byType(RegionBar),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(ignored.ignoring, isTrue);
  });

  testWidgets(
    'a trailing action sits at the right and keeps the badge centred',
    (tester) async {
      tester.view.physicalSize = const Size(400, 200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final store = RegionStore(SettingsStore.inMemory())..select(0);
      var taps = 0;
      await tester.pumpWidget(
        _app(
          store,
          RegionBar(
            trailing: IconButton(
              tooltip: 'action',
              onPressed: () => taps++,
              icon: const Icon(Icons.auto_awesome_outlined),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(RegionBar)));

      final action = tester.getRect(find.byTooltip('action'));
      expect(action.right, lessThanOrEqualTo(400));
      expect(action.left, greaterThanOrEqualTo(400 - RegionBar.actionWidth));
      // The selected badge is still in the middle of the screen.
      final badge = tester.getRect(find.text(l10n.regionNationwide).first);
      expect(badge.center.dx, moreOrLessEquals(200, epsilon: 1));

      await tester.tap(find.byTooltip('action'));
      expect(taps, 1);
    },
  );

  // The bar's tint fades out over the sky as the sheet rises. Fading the ink
  // with it took both through the same mid-grey whenever the theme's ink and
  // the sky's were of opposite polarity.
  group('ink over the sky', () {
    const night = Color(0xFF181B39);

    /// The bar over [sky] with a trailing action, [blend] and [dismiss]
    /// driven the way Home drives them from its sheet.
    Future<void> pumpBar(
      WidgetTester tester,
      RegionStore store, {
      required ThemeData theme,
      required ValueListenable<({double blend, double dismiss})> dials,
      required bool skyIsLight,
      Color? sky,
    }) {
      tester.view.physicalSize = const Size(800, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        _app(
          store,
          ValueListenableBuilder(
            valueListenable: dials,
            builder: (context, value, _) => RegionBar(
              blend: value.blend,
              dismiss: value.dismiss,
              skyIsLight: skyIsLight,
              sky: sky,
              trailing: IconButton(
                tooltip: 'action',
                onPressed: () {},
                icon: const Icon(Icons.auto_awesome_outlined),
              ),
            ),
          ),
          theme: theme,
        ),
      );
    }

    /// The ink the trailing action is drawn in.
    Color actionInk(WidgetTester tester) => tester
        .widget<IconButtonTheme>(
          find.descendant(
            of: find.byType(RegionBar),
            matching: find.byType(IconButtonTheme),
          ),
        )
        .data
        .style!
        .foregroundColor!
        .resolve(const {})!;

    /// The ink of the badge beside the selected one, which has no fill of
    /// its own and stands on the bar.
    Color neighbourInk(WidgetTester tester) =>
        tester.widget<Text>(find.text('中正區').first).style!.color!;

    testWidgets('opposite polarity: the theme ink holds, then hands over in '
        '${AppMotion.fast.inMilliseconds} ms', (tester) async {
      final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
      final dials = ValueNotifier((blend: 0.0, dismiss: 0.0));
      addTearDown(dials.dispose);
      final theme = AppTheme.light;
      final colors = theme.colorScheme;
      await pumpBar(
        tester,
        store,
        theme: theme,
        dials: dials,
        skyIsLight: false,
        sky: night,
      );
      await tester.pumpAndSettle();
      expect(actionInk(tester), colors.onSurface);
      expect(neighbourInk(tester), colors.onSurface);

      // Part of the way: the bar's own tint is still most of what is behind
      // the ink, so it is still the theme's — exactly, not a blend toward
      // white.
      for (final blend in [0.1, 0.2, 0.4]) {
        dials.value = (blend: blend, dismiss: 0);
        await tester.pumpAndSettle();
        expect(actionInk(tester), colors.onSurface, reason: 'blend $blend');
        expect(neighbourInk(tester), colors.onSurface, reason: 'blend $blend');
      }

      // Near the end the ground has gone dark. The frame it does is still the
      // theme's ink; the change is a short fade in time.
      dials.value = (blend: 0.95, dismiss: 0.5);
      await tester.pump();
      expect(actionInk(tester), colors.onSurface);
      await tester.pump(const Duration(milliseconds: 60));
      final mid = actionInk(tester);
      expect(mid, isNot(colors.onSurface));
      expect(mid.toARGB32(), isNot(0xFFFFFFFF));
      // The badges are on the same tween.
      expect(neighbourInk(tester), mid);
      await tester.pump(AppMotion.fast);
      expect(actionInk(tester).toARGB32(), 0xFFFFFFFF);
      expect(neighbourInk(tester).toARGB32(), 0xFFFFFFFF);

      // And back the same way when the sheet comes down.
      dials.value = (blend: 0.4, dismiss: 0);
      await tester.pump();
      expect(actionInk(tester).toARGB32(), 0xFFFFFFFF);
      await tester.pumpAndSettle();
      expect(actionInk(tester), colors.onSurface);
    });

    testWidgets('the hand-over is where the ground behind the bar turns dark', (
      tester,
    ) async {
      final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
      final dials = ValueNotifier((blend: 0.0, dismiss: 0.0));
      addTearDown(dials.dispose);
      final theme = AppTheme.light;
      final colors = theme.colorScheme;
      await pumpBar(
        tester,
        store,
        theme: theme,
        dials: dials,
        skyIsLight: false,
        sky: night,
      );

      double contrast(Color ink, Color ground) {
        final a = Color.alphaBlend(ink, ground).computeLuminance();
        final b = ground.computeLuminance();
        return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
      }

      // The sheet's trip through the reveal, as Home feeds the bar: the
      // blend is the reveal, and the bar starts to leave at 0.53 of it.
      var worst = double.infinity;
      var worstFaded = double.infinity;
      for (var i = 0; i <= 64; i++) {
        final blend = i / 64;
        final dismiss = ((blend - 8 / 15) / (7 / 15)).clamp(0.0, 1.0);
        dials.value = (blend: blend, dismiss: dismiss);
        await tester.pumpAndSettle();
        // What is behind the ink: the sheet under the bar, and what is left
        // of the bar's tint over it — the colour the bar really paints,
        // which fades toward a transparent black, at the opacity the whole
        // bar is leaving with.
        final sheet = Color.lerp(colors.surface, night, blend)!;
        final tint = Color.lerp(colors.surface, Colors.transparent, blend)!;
        expect(
          tester
              .widget<ColoredBox>(
                find
                    .descendant(
                      of: find.byType(RegionBar),
                      matching: find.byType(ColoredBox),
                    )
                    .first,
              )
              .color,
          tint,
        );
        final ground = Color.alphaBlend(
          tint.withValues(alpha: tint.a * (1 - dismiss)),
          sheet,
        );
        final ink = actionInk(tester);
        expect(
          ink.toARGB32(),
          anyOf(colors.onSurface.toARGB32(), 0xFFFFFFFF),
          reason: 'blend $blend',
        );
        final here = contrast(ink, ground);
        if (here < worst) worst = here;
        // What fading the ink with the blend made of the same ground.
        final faded = contrast(
          Color.lerp(colors.onSurface, Colors.white, blend)!,
          ground,
        );
        if (faded < worstFaded) worstFaded = faded;
      }
      expect(worst, greaterThan(3.7));
      expect(worstFaded, lessThan(1.6));
      expect(actionInk(tester).toARGB32(), 0xFFFFFFFF);
    });

    testWidgets('with no sky to read, the hand-over is at a fixed blend', (
      tester,
    ) async {
      final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
      final dials = ValueNotifier((blend: 0.79, dismiss: 0.0));
      addTearDown(dials.dispose);
      final theme = AppTheme.light;
      await pumpBar(
        tester,
        store,
        theme: theme,
        dials: dials,
        skyIsLight: false,
      );
      await tester.pumpAndSettle();
      expect(actionInk(tester), theme.colorScheme.onSurface);
      dials.value = (blend: 0.8, dismiss: 0.0);
      await tester.pumpAndSettle();
      expect(actionInk(tester).toARGB32(), 0xFFFFFFFF);
    });

    testWidgets('same polarity: the ink still fades with the blend', (
      tester,
    ) async {
      final store = RegionStore(SettingsStore.inMemory())..addSaved('6300100');
      final dials = ValueNotifier((blend: 0.0, dismiss: 0.0));
      addTearDown(dials.dispose);
      final theme = AppTheme.dark;
      final colors = theme.colorScheme;
      await pumpBar(
        tester,
        store,
        theme: theme,
        dials: dials,
        skyIsLight: false,
        sky: night,
      );
      await tester.pumpAndSettle();
      for (final blend in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        dials.value = (blend: blend, dismiss: 0);
        // The very frame: no tween stands between the blend and the ink.
        await tester.pump();
        final ink = Color.lerp(colors.onSurface, Colors.white, blend);
        expect(actionInk(tester), ink, reason: 'blend $blend');
        expect(neighbourInk(tester), ink, reason: 'blend $blend');
      }
      await tester.pumpAndSettle();
      expect(actionInk(tester).toARGB32(), 0xFFFFFFFF);
    });
  });

  testWidgets('the trailing action leaves with the bar', (tester) async {
    final store = RegionStore(SettingsStore.inMemory());
    var taps = 0;
    await tester.pumpWidget(
      _app(
        store,
        RegionBar(
          dismiss: 1,
          trailing: IconButton(
            tooltip: 'action',
            onPressed: () => taps++,
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('action'), warnIfMissed: false);
    expect(taps, 0);
  });
}
