/// The spectrogram layer's dots: which stations are on the map, what their
/// colours say, which one is marked, and which one a tap means.
library;

import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_colors.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_layer.dart';
import 'package:dpip/features/map/presentation/waveform/waveform_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../raster_timeline_harness.dart';
import 'fake_waveforms.dart';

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

  /// How strong each dot is on the ramp, by name; -1 for a hollow one.
  Map<String, num> levels() => {
    for (final feature
        in (map.sourceData[_source]!['features'] as List)
            .cast<Map<String, Object?>>())
      if (feature['properties'] case final Map<String, Object?> properties)
        properties['name']! as String: properties['level']! as num,
  };

  int draws() =>
      map.calls.where((call) => call == 'setGeoJsonSource:$_source').length;

  /// The layer's sheet, which loads the stations and follows them.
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
    expect(dots(), {'高雄市 KHH1': true, '臺南市 TNN1': false});
    expect(layer.bottomChromeFraction, WaveformSheet.usualExtent);
  });

  testWidgets('a station outside Taiwan has its place\'s name', (tester) async {
    waveforms.list.add(
      FakeWaveforms.station('ISG', null, network: 'PS', longitude: 124.2),
    );
    await start(tester);
    await open(tester);
    expect(dots(), {
      '高雄市 KHH1': true,
      '臺南市 TNN1': false,
      'Ishigaki ISG': false,
    });
  });

  testWidgets('a tap shows the nearest station within reach', (tester) async {
    await start(tester);
    await open(tester);

    // The camera is at zoom 7, where 44 px are a quarter of a degree.
    await layer.onMapTap(const LatLng(23.1, 120.1), map);
    await tester.pump(const Duration(milliseconds: 400));
    expect(dots(), {'高雄市 KHH1': false, '臺南市 TNN1': true});
    expect(settings.getString(SettingKeys.waveformStation), 'ET.TNN1');

    final before = draws();
    await layer.onMapTap(const LatLng(23.4, 120.2), map);
    await layer.onMapTap(const LatLng(24, 121), map);
    await tester.pump(const Duration(milliseconds: 400));
    expect(draws(), before, reason: 'out of reach changes nothing');
    expect(waveforms.opened, 1);
  });

  testWidgets('a dot is hollow without current data, and coloured by how much '
      'its station stands out', (tester) async {
    await start(tester);
    await open(tester);
    expect(levels(), {'高雄市 KHH1': -1, '臺南市 TNN1': -1});

    waveforms.connect();
    void send(int seconds, double amplitude) => waveforms.samples(
      AppTime.utc.subtract(Duration(seconds: seconds)),
      seconds.toDouble(),
      amplitude: amplitude,
    );
    send(120, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(levels(), {'高雄市 KHH1': 0, '臺南市 TNN1': -1});

    // Calm goes on, and the dots stay as they are.
    final before = draws();
    for (var i = 0; i < 5; i++) {
      send(1, 1.5);
      await tester.pump(const Duration(seconds: 1));
    }
    expect(draws(), before);

    // Thirty times the usual is 30 dB: half of the way from 10 to 50.
    send(4, 31.6);
    await tester.pump(const Duration(seconds: 1));
    expect(levels()['高雄市 KHH1'], closeTo(0.5, 0.07));
    await tester.pump(const Duration(seconds: 1));
    send(2, 1e5);
    await tester.pump(const Duration(seconds: 1));
    expect(levels(), {'高雄市 KHH1': 1, '臺南市 TNN1': -1});

    waveforms.disconnect();
    expect(levels(), {'高雄市 KHH1': -1, '臺南市 TNN1': -1});
  });

  testWidgets('the legend names both ends and the hollow dot, in the ramp\'s '
      'colours', (tester) async {
    await start(tester);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: layer.buildLegend)),
      ),
    );
    final strong = tester.getTopLeft(find.text('Strong')).dy;
    final usual = tester.getTopLeft(find.text('Usual')).dy;
    expect(strong, lessThan(usual));
    expect(tester.getTopLeft(find.text('No data')).dy, greaterThan(usual));
    final ramp = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => (c.decoration as BoxDecoration?)?.gradient)
        .whereType<LinearGradient>()
        .single;
    expect(ramp.begin, Alignment.bottomCenter);
    expect(ramp.colors, WaveformColors.ramp);
  });

  testWidgets(
    'is drawn again after the style reloads, and only once a change',
    (tester) async {
      await start(tester);
      await open(tester);
      layer.onStyleReset();
      await layer.render(map);
      expect(dots(), {'高雄市 KHH1': true, '臺南市 TNN1': false});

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
