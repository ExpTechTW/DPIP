/// [TemperatureMapLayer]: the plainest station layer — no chart clamp (unlike
/// humidity's fixed 0-100), no discrete buckets (unlike wind), just a value
/// reader and a seven-stop colour ramp. This pins which field it reads, that
/// the chart axis is left to auto-scale, and that the ramp is a true
/// interpolation, computed from the ramp itself rather than hand-guessed.
///
/// Never asserts on `decorate()` or any MapLibre call beyond the GeoJSON the
/// base class ends up publishing — this layer has no `decorate()` override at
/// all, so there is nothing of its own to pin there.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/layers/temperature_layer.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:dpip/features/map/presentation/widgets/station_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/widgets/map_color_legend.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../raster_timeline_harness.dart';
import 'weather_station_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('identity, unit and an un-clamped chart', () {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    expect(layer.id, 'temperature');
    expect(layer.icon, Icons.thermostat_outlined);
    expect(layer.unit, '°C');
    expect(layer.decimals, 1);
    // Unlike humidity's fixed 0-100, temperature leaves the chart to
    // auto-scale to whatever range the trend actually spans.
    expect(layer.chartMinY, isNull);
    expect(layer.chartMaxY, isNull);
  });

  testWidgets('label reads the localized temperature string', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(),
      ),
    );
    final context = tester.element(find.byType(Scaffold));
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    expect(
      layer.label(context),
      AppLocalizations.of(context).mapLayerTemperature,
    );
  });

  testWidgets('only Taipei 466920 carries the three cold-air threshold lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(),
      ),
    );
    final context = tester.element(find.byType(Scaffold));
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    final l10n = AppLocalizations.of(context);

    final taipei = layer.referenceLines(context, '466920');
    expect(taipei, hasLength(3));
    expect([for (final line in taipei) line.value], [14.4, 12.4, 10.4]);
    expect(
      [for (final line in taipei) line.label],
      [
        l10n.chartContinentalColdAirMassThreshold('14.4'),
        l10n.chartStrongContinentalColdAirMassThreshold('12.4'),
        l10n.chartColdWaveThreshold('10.4'),
      ],
    );
    // The guide lines take the map ramp's own colour at each threshold (the
    // ramp is colour-vision corrected, so derive expectations from it rather
    // than hardcoding ARGB values).
    expect(
      [for (final line in taipei) line.color],
      [for (final line in taipei) rampColor(layer.colorStops, line.value)],
    );
    expect(
      layer.referenceLineNote(context, '466920'),
      l10n.chartTemperatureThresholdNote,
    );

    // The cold-air classification is keyed to the Taipei station only;
    // another station's low reading is none of these by definition.
    for (final id in [stationFullId, stationEmptyId, 'C0A010']) {
      expect(layer.referenceLines(context, id), isEmpty, reason: id);
      expect(layer.referenceLineNote(context, id), isNull, reason: id);
    }
  });

  test('valueOf reads the temperature, null without one', () {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    expect(layer.valueOf(fullObservation), 27.8);
    expect(layer.valueOf(emptyObservation), isNull);
  });

  test('trendOf is the trend\'s temperature series unchanged', () {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    expect(layer.trendOf(fixtureTrend), fixtureTrend.temperature);
  });

  test('colorStops mirror the seven-stop CWA temperature scale exactly', () {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    expect(layer.colorStops, const [
      (-20.0, '#4d4e51'),
      (-10.0, '#0000ff'),
      (0.0, '#308fff'),
      (10.0, '#6fc1b2'),
      (20.0, '#f6e78f'),
      (30.0, '#ff4500'),
      (40.0, '#81249D'),
    ]);
  });

  group('rendered station data', () {
    test('reading and valueColor read the fully observed station', () async {
      final layer = TemperatureMapLayer(FakeStationWeatherRepository());
      await layer.render(RecordingMapController());

      expect(layer.reading(stationFullId), '27.8 °C');
      // Genuinely interpolated (27.8 sits strictly between the 20 and 30
      // stops), computed from the ramp directly rather than re-guessed by hand.
      final expected = rampColor(const [
        (20, '#f6e78f'),
        (30, '#ff4500'),
      ], 27.8);
      expect(layer.valueColor(stationFullId), expected);
    });

    test(
      'reading and valueColor are null without a temperature reading',
      () async {
        final layer = TemperatureMapLayer(FakeStationWeatherRepository());
        await layer.render(RecordingMapController());

        for (final id in [stationEmptyId, stationSpeedOnlyId]) {
          expect(layer.reading(id), isNull, reason: id);
          expect(layer.valueColor(id), isNull, reason: id);
        }
      },
    );

    test(
      'only the station with a temperature reading reaches the source',
      () async {
        final layer = TemperatureMapLayer(FakeStationWeatherRepository());
        final controller = RecordingMapController();
        await layer.render(controller);

        final geoJson = controller.sourceData['wx-temperature-src']!;
        final features = List<Map<String, dynamic>>.from(
          geoJson['features'] as List,
        );
        expect(features, hasLength(1));
        expect((features.single['properties'] as Map)['id'], stationFullId);
      },
    );

    test(
      'render mounts only the shared dot + label layers, no overlay of its own',
      () async {
        final layer = TemperatureMapLayer(FakeStationWeatherRepository());
        final controller = RecordingMapController();
        await layer.render(controller);

        expect(controller.calls, [
          'removeLayer:wx-temperature-circle',
          'removeLayer:wx-temperature-label',
          'removeSource:wx-temperature-src',
          'addSource:wx-temperature-src',
          'addCircleLayer:wx-temperature-circle',
          'addSymbolLayer:wx-temperature-label',
        ]);
      },
    );
  });

  test(
    'readingIcon has nothing to draw — temperature is a text-only reading',
    () async {
      final layer = TemperatureMapLayer(FakeStationWeatherRepository());
      await layer.render(RecordingMapController());
      expect(layer.readingIcon(stationFullId), isNull);
    },
  );

  test(
    'trend decodes through the base seriesOf, with no direction channel',
    () async {
      final repository = FakeStationWeatherRepository();
      final layer = TemperatureMapLayer(repository);

      final result = await layer.trend(stationFullId, '7d');

      expect(repository.trendRequests, [stationFullId]);
      expect(repository.trendRanges, ['7d']);
      final series = result.valueOrNull!;
      expect(series.times, fixtureTrend.times);
      expect(series.values, fixtureTrend.temperature);
      expect(series.directions, isNull);
    },
  );

  testWidgets('buildLegend shows the ungraded colour scale for the unit', (
    tester,
  ) async {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    // ColorScaleLegend reads AppLocalizations unconditionally (line 99 of
    // map_color_legend.dart builds l10n before it ever checks banded/unit),
    // so it needs a real delegate even though this card shows no localized text.
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(builder: (context) => layer.buildLegend(context)),
        ),
      ),
    );

    final legend = tester.widget<ColorScaleLegend>(
      find.byType(ColorScaleLegend),
    );
    expect(legend.stops, layer.colorStops);
    expect(legend.unit, '°C');
    expect(legend.banded, isFalse);
  });

  test(
    'a nearby tap selects the station; a miss and an empty one do not',
    () async {
      final layer = TemperatureMapLayer(FakeStationWeatherRepository());
      final map = RecordingMapController();
      await layer.render(map);

      await layer.onMapTap(const LatLng(22.62, 120.31), map);
      expect(layer.selection.value, isNull);

      await layer.onMapTap(const LatLng(0, 0), map);
      expect(layer.selection.value, isNull);

      await layer.onMapTap(const LatLng(25.04, 121.51), map);
      expect(layer.selection.value, stationFullId);
      expect(layer.stationName(stationFullId), '測站一');
      expect(layer.stationSubtitle(stationFullId), '臺北市 · 中正區');
      expect(layer.stationName('missing'), 'missing');
      expect(layer.stationSubtitle('missing'), isNull);
      expect(layer.bottomChromeFraction, StationSheet.peekExtent);

      final before = layer.selectionRevision.value;
      layer.selectFeature(stationFullId);
      expect(layer.selectionRevision.value, before + 1);

      layer.close();
      expect(layer.selection.value, isNull);
      await layer.clear(map);
      expect(map.calls, contains('removeSource:wx-temperature-src'));
    },
  );

  testWidgets('the sheet names the station a tap selected', (tester) async {
    final layer = TemperatureMapLayer(FakeStationWeatherRepository());
    final map = RecordingMapController();
    await layer.render(map);
    await layer.onMapTap(const LatLng(25.04, 121.51), map);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh', 'TW'),
        home: Scaffold(
          body: Builder(builder: (context) => layer.buildSheet(context)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('測站一'), findsOneWidget);
  });
}
