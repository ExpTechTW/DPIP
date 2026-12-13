import 'dart:async';

import 'package:dpip/core/account/account_auth_api.dart';
import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/location_monitor.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/platform/background_location.dart';
import 'package:dpip/core/platform/device_sensors.dart';
import 'package:dpip/core/platform/live_activity_authorization.dart';
import 'package:dpip/core/platform/secret_store.dart';
import 'package:dpip/core/platform/web_auth.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/astro/tle_store.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/storage/app_database.dart';
import 'package:dpip/core/weather/weather_day_recorder.dart';
import 'package:dpip/core/meshtastic/domain/dpip_mesh_gateway.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/data/mesh_store.dart';
import 'package:dpip/core/meshtastic/mesh_alerts.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/meshtastic/mesh_unread.dart';
import 'package:dpip/core/diagnostics/dump_uploader.dart';
import 'package:dpip/core/diagnostics/haste_api.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/endpoint_health.dart';
import 'package:dpip/core/network/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/network/status_page_monitor.dart';
import 'package:dpip/core/notifications/live_activity_registration.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/realtime/realtime_service.dart';
import 'package:dpip/core/settings/default_map_layer_controller.dart';
import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/map_layer_order_controller.dart';
import 'package:dpip/core/settings/map_layer_visibility_controller.dart';
import 'package:dpip/core/settings/map_reference_outline_controller.dart';
import 'package:dpip/core/settings/onboarding_store.dart';
import 'package:dpip/core/settings/release_highlights_store.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/color_vision_controller.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/theme_controller.dart';
import 'package:dpip/core/speech/speech_service.dart';
import 'package:dpip/shared/map/map_tile_cache.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// App-wide, feature-agnostic providers: settings and shared services.
///
/// The first entry in the aggregate list in `app.dart`; feature modules add
/// their own after it.
List<SingleChildWidget> coreProviders(SharedDeps deps) => [
  ChangeNotifierProvider<RegionSelection>.value(value: deps.regions),
  ChangeNotifierProvider<ExperimentalSettings>.value(value: deps.experimental),
  // Not lazy: the probe starts with the app, so by the time a page that needs
  // a sensor opens, the answer is already in rather than arriving under the
  // user's eyes.
  ChangeNotifierProvider<DeviceSensors>(
    create: (_) {
      final sensors = DeviceSensors();
      unawaited(sensors.resolve());
      return sensors;
    },
    lazy: false,
  ),
  ChangeNotifierProvider<RegionStore>.value(value: deps.regionStore),
  // The weather history's writer, so Home can file each realtime answer it
  // already paid for without importing a store or being handed a dependency
  // through its provider list.
  Provider<WeatherDayRecorder>.value(value: deps.weatherDayRecorder),
  ChangeNotifierProvider<OnboardingStore>.value(value: deps.onboarding),
  ChangeNotifierProvider<ReleaseHighlightsStore>.value(
    value: deps.releaseHighlights,
  ),
  ChangeNotifierProvider<LocaleController>.value(value: deps.locale),
  ChangeNotifierProvider<ThemeController>.value(value: deps.theme),
  ChangeNotifierProvider<ColorVisionController>.value(value: deps.colorVision),
  ChangeNotifierProvider<DisplaySettings>.value(value: deps.display),
  ChangeNotifierProvider<DefaultMapLayerController>.value(
    value: deps.defaultMapLayer,
  ),
  ChangeNotifierProvider<MapLayerOrderController>.value(
    value: deps.mapLayerOrder,
  ),
  ChangeNotifierProvider<MapLayerVisibilityController>.value(
    value: deps.mapLayerVisibility,
  ),
  ChangeNotifierProvider<MapReferenceOutlineController>.value(
    value: deps.mapReferenceOutline,
  ),
  Provider<SettingsStore>.value(value: deps.settings),
  Provider<AppDatabase>.value(value: deps.database),
  Provider<TleStore>.value(value: deps.tleStore),
  Provider<TownDirectory>.value(value: deps.townDirectory),
  Provider<Future<TownBoundaries>>.value(value: deps.townBoundaries),
  Provider<LocationService>.value(value: deps.locationService),
  ChangeNotifierProvider<LocationMonitor>.value(value: deps.locationMonitor),
  ChangeNotifierProvider<LocationMode>.value(value: deps.locationMode),
  // Exposed for the developer page's health readout; the arming itself is
  // driven from the app shell, not from a page.
  Provider<BackgroundLocationService>.value(value: deps.backgroundLocation),
  // Watched by the More tab's badge and its 權限檢查 row.
  ChangeNotifierProvider<PermissionHealth>.value(value: deps.permissionHealth),
  Provider<RealtimeService>.value(value: deps.realtimeService),
  Provider<NotificationService>.value(value: deps.notificationService),
  // The Developer page's Live Activity rows: the switch and token, and how
  // the last report went.
  Provider<LiveActivityAuthorization>(
    create: (_) => LiveActivityAuthorization(),
  ),
  // On Android the same slot holds the Live Update report, which those rows
  // do not describe.
  Provider<LiveActivityRegistration?>.value(
    value: switch (deps.liveRegistration) {
      final LiveActivityRegistration registration => registration,
      _ => null,
    },
  ),
  Provider<SpeechService>(
    create: (_) => SystemSpeechService(),
    dispose: (_, speech) => speech.dispose(),
  ),
  Provider<MeshtasticService>.value(value: deps.meshtastic),
  ChangeNotifierProvider<MeshLink>.value(value: deps.meshLink),
  ChangeNotifierProvider<MeshAlerts>.value(value: deps.meshAlerts),
  ChangeNotifierProvider<MeshNodeStore>.value(value: deps.meshNodes),
  // The More tab's red dot follows it; the chat controller writes it.
  ChangeNotifierProvider<MeshUnread>.value(value: deps.meshUnread),
  Provider<MeshStore?>.value(value: deps.meshStore),
  Provider<DpipMeshGateway>.value(value: deps.meshGateway),
  Provider<ApiClient>.value(value: deps.apiClient),
  // Lazy: no key-storage read at launch. The More tab, or a sign-in answer
  // that started the app, is what first asks for it.
  ChangeNotifierProvider<AccountController>(
    create: (_) => AccountController(
      settings: deps.settings,
      secrets: PlatformSecretStore(),
      auth: AccountAuthApi(deps.apiClient),
      webAuth: const PlatformWebAuth(),
    ),
  ),
  // Where a diagnostics dump goes. The contract rather than the paste service
  // behind it, so a page depends on "somewhere to send this" and not on Haste.
  Provider<DumpUploader>.value(value: HasteApi(deps.apiClient)),
  // Fed by ApiClient on every request outcome; with StatusPageMonitor, drives the
  // More tab's server-status dot.
  ChangeNotifierProvider<EndpointHealthMonitor>.value(
    value: deps.endpointHealth,
  ),
  ChangeNotifierProvider<StatusPageMonitor>.value(value: deps.statusPage),
  // Nullable — absent when the cache DB couldn't open; read by the Debug page.
  Provider<EtagCacheStore?>.value(value: deps.etagCache),
  Provider<NetworkUsageStore?>.value(value: deps.networkUsage),
  // MapLibre's tile authority — map surfaces warm through it. Nullable for the
  // same reason as the cache above.
  Provider<MapTileCache?>.value(value: deps.mapTileCache),
];
