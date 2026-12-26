/// The backdrop overrides on the experimental page are two independent axes.
/// A check that stays on the previous mode, or a weather tap that also moves
/// the sky, would make the home backdrop lie about which override is in force.
library;

import 'package:dpip/core/platform/device/device_sensors.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/settings/sky_time_mode.dart';
import 'package:dpip/core/settings/weather_mode.dart';
import 'package:dpip/features/settings/presentation/pages/experimental_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const Size _tall = Size(400, 4000);

Future<ExperimentalSettings> _pump(
  WidgetTester tester, {
  int? weatherCode,
}) async {
  tester.view.physicalSize = _tall;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // Both overrides wait for the Developer page's unlock; these tests are
  // about what they do once they are listed.
  final settings = ExperimentalSettings(SettingsStore.inMemory());
  await settings.unlock();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        // A phone with an accelerometer, as the page is on most devices.
        ChangeNotifierProvider.value(
          value: DeviceSensors.known(const {DeviceSensor.accelerometer}),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ExperimentalPage(watchWeatherCode: (_) => weatherCode),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

Future<AppLocalizations> _en() =>
    AppLocalizations.delegate.load(const Locale('en'));

void main() {
  testWidgets('every weather and sky mode is offered, auto checked', (
    tester,
  ) async {
    final settings = await _pump(tester);
    final l10n = await _en();

    expect(settings.weatherMode, WeatherMode.auto);
    expect(settings.skyTimeMode, SkyTimeMode.auto);
    expect(find.text(l10n.experimentalFeatures), findsOneWidget);
    for (final label in [
      l10n.weatherModeAuto,
      l10n.weatherModeClear,
      l10n.weatherModeCloudy,
      l10n.weatherModeOvercast,
      l10n.weatherModeRain,
      l10n.weatherModeSnow,
      l10n.weatherModeSand,
      l10n.weatherModeFog,
      l10n.weatherModeThunderstorm,
      l10n.skyTimeDawn,
      l10n.skyTimeSunrise,
      l10n.skyTimeMorning,
      l10n.skyTimeNoon,
      l10n.skyTimeAfternoon,
      l10n.skyTimeGolden,
      l10n.skyTimeSunset,
      l10n.skyTimeDusk,
      l10n.skyTimeNight,
    ]) {
      expect(find.text(label), findsWidgets, reason: 'missing "$label"');
    }
    expect(find.textContaining('${l10n.skyTimeAuto} ('), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));
  });

  testWidgets('Auto names the weather the station reports', (tester) async {
    await _pump(tester, weatherCode: 200);
    final l10n = await _en();

    expect(
      find.text(
        l10n.autoResolved(l10n.weatherModeAuto, l10n.weatherModeCloudy),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Auto stays plain until the station has a code', (tester) async {
    await _pump(tester);
    final l10n = await _en();

    expect(find.text(l10n.weatherModeAuto), findsOneWidget);
  });

  testWidgets('tapping rain then noon moves only that axis', (tester) async {
    final settings = await _pump(tester);
    final l10n = await _en();

    await tester.tap(find.text(l10n.weatherModeRain));
    await tester.pumpAndSettle();
    expect(settings.weatherMode, WeatherMode.rain);
    expect(settings.skyTimeMode, SkyTimeMode.auto);

    await tester.tap(find.text(l10n.skyTimeNoon));
    await tester.pumpAndSettle();
    expect(settings.weatherMode, WeatherMode.rain);
    expect(settings.skyTimeMode, SkyTimeMode.noon);

    await tester.tap(find.text(l10n.weatherModeRain));
    await tester.pumpAndSettle();
    expect(settings.weatherMode, WeatherMode.rain);
  });
}
