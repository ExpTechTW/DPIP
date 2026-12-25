/// The spectrogram layer's dots: which stations are on the map, which one is
/// marked, and which one a tap means.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/layers/waveform_layer.dart';
import 'package:dpip/features/map/presentation/widgets/waveform_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../raster_timeline_harness.dart';
import '../fake_waveforms.dart';

const _source = 'waveform-station-src';

void main() {
  late FakeWaveforms waveforms;
  late SettingsStore settings;
  late WaveformMapLayer layer;
  late RecordingMapController map;

  setUp(() {
    waveforms = FakeWaveforms();
    settings = SettingsStore.inMemory();
    map = RecordingMapController();
  });

  /// Not in [setUp]: the test's clock only drives what was made under it.
  Future<void> start(WidgetTester tester) {
    installTime(tester.binding.clock.now);
    layer = WaveformMapLayer(waveforms, settings);
    return layer.render(map);
  }

  /// The dots on the map, by name, and whether each is the one marked.
  Map<String, bool> dots() => {
    for (final feature
        in (map.sourceData[_source]!['features'] as List)
            .cast<Map<String, Object?>>())
      if (feature['properties'] case final Map<String, Object?> properties)
        properties['name']! as String: properties['selected'] == 1,
  };

  int draws() =>
      map.calls.where((call) => call == 'setGeoJsonSource:$_source').length;

  /// The layer's sheet, which loads the stations and follows one.
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: layer.buildSheet)),
      ),
    );
    await tester.pump();
    await tester.pump(Duration.zero);
  }

  testWidgets('draws the stations once they load, the one shown marked', (
    tester,
  ) async {
    await start(tester);
    expect(dots(), isEmpty);

    await open(tester);
    expect(dots(), {'高雄市': true, '臺南市': false});
    expect(layer.bottomChromeFraction, WaveformSheet.restExtent);
  });

  testWidgets('a station outside Taiwan has its place\'s name', (tester) async {
    waveforms.list.add(
      FakeWaveforms.station('ISG', null, network: 'PS', longitude: 124.2),
    );
    await start(tester);
    await open(tester);
    expect(dots(), {'高雄市': true, '臺南市': false, 'Ishigaki': false});
  });

  testWidgets('a tap shows the nearest station within reach', (tester) async {
    await start(tester);
    await open(tester);

    // The camera is at zoom 7, where 44 px are a quarter of a degree.
    await layer.onMapTap(const LatLng(23.1, 120.1), map);
    await tester.pump(const Duration(milliseconds: 400));
    expect(dots(), {'高雄市': false, '臺南市': true});
    expect(waveforms.followed?.code, 'TNN1');
    expect(settings.getString(SettingKeys.waveformStation), 'ET.TNN1');

    final before = draws();
    await layer.onMapTap(const LatLng(23.4, 120.2), map);
    await layer.onMapTap(const LatLng(24, 121), map);
    await tester.pump(const Duration(milliseconds: 400));
    expect(waveforms.opened, 2, reason: 'out of reach changes nothing');
    expect(draws(), before);
  });

  testWidgets('does not redraw for the trace', (tester) async {
    await start(tester);
    await open(tester);
    final before = draws();
    waveforms.connect();
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('This station is not sending data'), findsOneWidget);
    expect(draws(), before);
  });

  testWidgets(
    'is drawn again after the style reloads, and only once a change',
    (tester) async {
      await start(tester);
      await open(tester);
      layer.onStyleReset();
      await layer.render(map);
      expect(dots(), {'高雄市': true, '臺南市': false});

      final before = draws();
      await layer.onMapTap(const LatLng(23, 120.2), map);
      expect(draws(), before + 1);
    },
  );

  testWidgets('leaves nothing on the map, and no connection', (tester) async {
    await start(tester);
    await open(tester);
    expect(waveforms.open, 1);

    await layer.clear(map);
    await tester.pumpWidget(const SizedBox());
    expect(waveforms.open, 0);
    expect(map.calls, contains('removeSource:$_source'));
    final before = draws();
    await layer.onMapTap(const LatLng(23, 120.2), map);
    expect(draws(), before);
  });
}
