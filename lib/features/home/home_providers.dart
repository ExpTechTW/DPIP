import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/weather/weather_day_recorder.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/events/domain/event_repository.dart';
import 'package:dpip/features/home/presentation/home_active_events_controller.dart';
import 'package:dpip/features/home/presentation/home_reset_signal.dart';
import 'package:dpip/features/home/presentation/home_sheet_extent.dart';
import 'package:dpip/features/home/presentation/home_weather_controller.dart';
import 'package:dpip/features/weather/domain/current_weather_widget_sync.dart';
import 'package:dpip/features/weather/domain/meteor_weather_repository.dart';
import 'package:dpip/features/weather/domain/rain_hour_trend_repository.dart';
import 'package:dpip/features/weather/domain/weather_realtime.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/map/map_station_handoff.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

typedef CurrentWeatherWidgetPublish = Future<void> Function({
  required String regionCode,
  required WeatherRealtime weather,
});

typedef CurrentWeatherWidgetClear = Future<void> Function();

/// Whether this platform has a home-screen Widget fed by the app's own Home
/// selection.
///
/// iOS and Android both do; the writer each one is given decides how the
/// snapshot reaches the platform, and the Home controller does not care which.
bool _hasHomeScreenWidget(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.android;

/// Adapts the home controller callback to the Widget coordinator.
@visibleForTesting
RealtimeWeatherLoadedCallback? createCurrentWeatherWidgetCallback({
  required TargetPlatform platform,
  required CurrentWeatherWidgetPublish publish,
}) {
  if (!_hasHomeScreenWidget(platform)) return null;

  return (regionCode, weather) =>
      publish(regionCode: regionCode, weather: weather);
}

/// Composes Home's "realtime arrived" hook: publish the Widget snapshot (where
/// the platform has one) and file the day's weather into the local history.
///
/// The history entry is written **only for the user's own location**. Home can
/// resolve a region that is not where they are — a saved township, the 全國
/// overview, a search result — and a year of "the weather here" assembled from
/// somewhere else is worse than no record at all. `isOwnLocation` is that test,
/// kept outside so the two authorities (the pinned township, the region the
/// location resolved to) stay in the code that owns them.
@visibleForTesting
RealtimeWeatherLoadedCallback composeRealtimeLoadedCallback({
  required RealtimeWeatherLoadedCallback? publish,
  required WeatherDayRecorder recorder,
  required bool Function(String regionCode) isOwnLocation,
}) {
  return (regionCode, weather) async {
    if (publish != null) await publish(regionCode, weather);
    if (!isOwnLocation(regionCode)) return;
    await recorder.record(
      regionCode,
      time: weather.time,
      temperature: weather.data.temperature,
      rain1h: weather.data.rain,
    );
  };
}

/// The invalidation callback for the platform's Widget.
///
/// Android widgets own their location independently of Home. Even a source-
/// scoped clear would erase a valid snapshot a desktop widget still shows, so
/// Home invalidation must not clear Android's cache. Keep iOS's existing clear.
@visibleForTesting
RealtimeWeatherInvalidatedCallback?
createCurrentWeatherWidgetInvalidatedCallback({
  required TargetPlatform platform,
  required CurrentWeatherWidgetClear clear,
}) {
  if (platform != TargetPlatform.iOS) return null;

  return clear;
}

/// Home providers: sheet-extent chrome, tab-reset, map hand-offs, weather
/// (header + forecast), and active-events (collapsed sheet) — the latter reads
/// [EventRepository] from `eventsProviders`.
List<SingleChildWidget> homeProviders() => [
  ChangeNotifierProvider(create: (_) => HomeSheetExtent()),
  ChangeNotifierProvider(create: (_) => HomeResetSignal()),
  ChangeNotifierProvider(create: (_) => MapCameraHandoff()),
  ChangeNotifierProvider(create: (_) => MapStationHandoff()),
  ChangeNotifierProvider<HomeWeatherController>(
    create: (context) {
      final regions = context.read<RegionStore>();
      final directory = context.read<TownDirectory>();
      final widgetSync = context.read<CurrentWeatherWidgetSync>();
      final recorder = context.read<WeatherDayRecorder>();
      final locationMode = context.read<LocationMode>();

      return HomeWeatherController(
        context.read<MeteorWeatherRepository>(),
        context.read<RainHourTrendRepository>(),
        regions,
        directory,
        gpsFix: context.read<LocationService>().currentFix,
        onRealtimeLoaded: composeRealtimeLoadedCallback(
          publish: createCurrentWeatherWidgetCallback(
            platform: defaultTargetPlatform,
            publish: widgetSync.publish,
          ),
          recorder: recorder,
          isOwnLocation: (code) =>
              code == regions.currentCode ||
              code == locationMode.manualTown?.code,
        ),
        onRealtimeInvalidated: createCurrentWeatherWidgetInvalidatedCallback(
          platform: defaultTargetPlatform,
          clear: widgetSync.clear,
        ),
      );
    },
  ),
  ChangeNotifierProvider<HomeActiveEventsController>(
    create: (context) => HomeActiveEventsController(
      context.read<EventRepository>(),
      context.read<RegionStore>(),
    ),
  ),
];
