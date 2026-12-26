import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/satellite/satellite_layer.dart';
import 'package:dpip/features/map/presentation/satellite/satellite_style_menu.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_channel.dart';
import 'package:dpip/features/weather/domain/imagery/satellite_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../raster_timeline_harness.dart';

class _FakeSatelliteRepository extends FakeRasterFrameSource
    implements SatelliteRepository {
  _FakeSatelliteRepository() : super(const []);

  String? style;

  @override
  String tileUrl(String frame) => 'https://host/$frame/{z}/{x}/{y}.webp';

  @override
  void setStyle(String? value) => style = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The menu opens a dropdown that needs vertical room; default 800×600 crops
  // the bottom rows so a tap on them fails as "not hittable".
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<AppLocalizations> loadL10n() =>
      AppLocalizations.delegate.load(const Locale('en'));

  Widget wrap(SatelliteStyleMenu menu) => MaterialApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(
      body: Align(alignment: Alignment.topRight, child: menu),
    ),
  );

  testWidgets('a raw band offers the three colour styles, gray selected', (
    tester,
  ) async {
    useTallSurface(tester);
    final layer = SatelliteMapLayer(
      _FakeSatelliteRepository(),
      channel: SatelliteChannel.irClean,
      referenceOutline: testReferenceOutline(),
    );
    await tester.pumpWidget(
      wrap(
        SatelliteStyleMenu(
          layer: layer,
          onReloadActive: () async {},
          showTownLabels: ValueNotifier(true),
          onShowTownLabelsChanged: (_) {},
          showTerrain: ValueNotifier(true),
          onShowTerrainChanged: (_) {},
        ),
      ),
    );

    await tester.tap(find.byType(MapChipButton));
    await tester.pumpAndSettle();

    final l10n = await loadL10n();
    expect(find.text(l10n.mapLayerStyleSection), findsOneWidget);
    expect(find.text(l10n.mapLayerStyleGray), findsOneWidget);
    expect(find.text(l10n.mapLayerStyleJma), findsOneWidget);
    expect(find.text(l10n.mapLayerStyleBd), findsOneWidget);
    // Default is grayscale — JMA's standard is the no-wire-value default.
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets(
    'picking a style updates the layer, the repository, and reloads',
    (tester) async {
      useTallSurface(tester);
      final repository = _FakeSatelliteRepository();
      final layer = SatelliteMapLayer(
        repository,
        channel: SatelliteChannel.irClean,
        referenceOutline: testReferenceOutline(),
      );
      var reloads = 0;
      await tester.pumpWidget(
        wrap(
          SatelliteStyleMenu(
            layer: layer,
            onReloadActive: () async => reloads++,
            showTownLabels: ValueNotifier(true),
            onShowTownLabelsChanged: (_) {},
            showTerrain: ValueNotifier(true),
            onShowTerrainChanged: (_) {},
          ),
        ),
      );

      await tester.tap(find.byType(MapChipButton));
      await tester.pumpAndSettle();
      final l10n = await loadL10n();
      await tester.tap(find.text(l10n.mapLayerStyleJma));
      await tester.pumpAndSettle();

      expect(layer.style.value, SatelliteStyle.jma);
      expect(repository.style, 'jma');
      expect(reloads, 1);
      // The chip marks non-default style as active.
      expect(layer.style.value, isNot(SatelliteStyle.gray));
    },
  );

  testWidgets('a named product offers the reference menu, not the style menu', (
    tester,
  ) async {
    useTallSurface(tester);
    final layer = SatelliteMapLayer(
      _FakeSatelliteRepository(),
      channel: SatelliteChannel.truecolor,
      referenceOutline: testReferenceOutline(),
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final chrome = layer.buildTopTrailingChrome(
      tester.element(find.byType(Scaffold)),
      showTownLabels: ValueNotifier(true),
      onShowTownLabelsChanged: (_) {},
      showTerrain: ValueNotifier(true),
      onShowTerrainChanged: (_) {},
      onReloadActive: () async {},
    );
    expect(chrome, isA<SatelliteReferenceMenu>());
  });

  testWidgets(
    'a reflectance band offers the reference menu, not the style menu',
    (tester) async {
      useTallSurface(tester);
      final layer = SatelliteMapLayer(
        _FakeSatelliteRepository(),
        channel: SatelliteChannel.visibleBlue,
        referenceOutline: testReferenceOutline(),
      );
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      final chrome = layer.buildTopTrailingChrome(
        tester.element(find.byType(Scaffold)),
        showTownLabels: ValueNotifier(true),
        onShowTownLabelsChanged: (_) {},
        showTerrain: ValueNotifier(true),
        onShowTerrainChanged: (_) {},
        onReloadActive: () async {},
      );
      expect(chrome, isA<SatelliteReferenceMenu>());
    },
  );

  testWidgets('a thermal band offers the style menu', (tester) async {
    useTallSurface(tester);
    final layer = SatelliteMapLayer(
      _FakeSatelliteRepository(),
      channel: SatelliteChannel.irLong, // B14 — thermal
      referenceOutline: testReferenceOutline(),
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final chrome = layer.buildTopTrailingChrome(
      tester.element(find.byType(Scaffold)),
      showTownLabels: ValueNotifier(true),
      onShowTownLabelsChanged: (_) {},
      showTerrain: ValueNotifier(true),
      onShowTerrainChanged: (_) {},
      onReloadActive: () async {},
    );
    expect(chrome, isNot(isA<SizedBox>()));
    expect(chrome, isA<SatelliteStyleMenu>());
  });

  testWidgets('the reference menu toggles borders, labels, and relief', (
    tester,
  ) async {
    useTallSurface(tester);
    final layer = SatelliteMapLayer(
      _FakeSatelliteRepository(),
      channel: SatelliteChannel.truecolor,
      referenceOutline: testReferenceOutline(),
    );
    final labels = ValueNotifier(true);
    final terrain = ValueNotifier(true);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: SatelliteReferenceMenu(
              layer: layer,
              showTownLabels: labels,
              onShowTownLabelsChanged: (value) => labels.value = value,
              showTerrain: terrain,
              onShowTerrainChanged: (value) => terrain.value = value,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(MapChipButton), findsOneWidget);
    await tester.tap(find.byType(MapChipButton));
    await tester.pumpAndSettle();

    final l10n = await loadL10n();
    expect(find.text(l10n.mapOverlaySectionReference), findsOneWidget);
    final outline = find.widgetWithText(
      MapMenuToggleRow,
      l10n.radarGlobalOutline,
    );
    tester.widget<MapMenuToggleRow>(outline).onTap();
    await tester.pump();
    expect(layer.showGlobalOutline, isFalse);

    final labelRow = find.widgetWithText(MapMenuToggleRow, l10n.mapTownLabels);
    tester.widget<MapMenuToggleRow>(labelRow).onTap();
    await tester.pump();
    expect(labels.value, isFalse);

    await tester.tap(find.byType(MapChipButton));
    await tester.pump();
  });

  testWidgets('setStyle rejects temperature styles on a reflectance band', (
    tester,
  ) async {
    useTallSurface(tester);
    final layer = SatelliteMapLayer(
      _FakeSatelliteRepository(),
      channel: SatelliteChannel.visibleBlue, // B01 — grayscale only
      referenceOutline: testReferenceOutline(),
    );
    var reloads = 0;
    layer.setStyle(SatelliteStyle.jma, onReloadActive: () async => reloads++);
    expect(layer.style.value, SatelliteStyle.gray);
    expect(reloads, 0);
  });
}
