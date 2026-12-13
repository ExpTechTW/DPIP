import 'dart:async';

import 'package:dpip/app/router/app_router.dart';
import 'package:dpip/app/router/notification_routes.dart';
import 'package:dpip/app/router/route_visits.dart';
import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/core/diagnostics/startup_report.dart';
import 'package:dpip/core/geo/device_location_reporter.dart';
import 'package:dpip/core/geo/device_registration.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/geo/location_monitor.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/notify_request_lane.dart';
import 'package:dpip/core/network/status_page_monitor.dart';
import 'package:dpip/core/notifications/notify_report_registration.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/notification_taps.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/platform/background_location.dart';
import 'package:dpip/core/platform/widget_home_intent.dart';
import 'package:dpip/core/platform/widget_location_catalog_coordinator.dart';
import 'package:dpip/core/realtime/realtime_lifecycle.dart';
import 'package:dpip/core/realtime/realtime_service.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/locale_controller.dart';
import 'package:dpip/core/settings/onboarding_store.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/core/settings/color_vision_controller.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/theme_controller.dart';
import 'package:dpip/core/usage/usage_recorder.dart';
import 'package:dpip/shared/map/base_map.dart';
import 'package:dpip/shared/map/map_camera_handoff.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// The root widget of the application.
///
/// Installs the aggregated [providers] (assembled per-feature in `bootstrap`)
/// and wires routing, theming, and the app-level service lifecycle. It stays
/// feature-agnostic: adding a feature adds providers to the list, never a field
/// here.
class DpipApp extends StatelessWidget {
  const DpipApp({super.key, required this.deps, required this.providers});

  /// Shared infrastructure the service host needs (realtime + notifications).
  final SharedDeps deps;

  /// Every feature's providers, aggregated in `bootstrap`.
  final List<SingleChildWidget> providers;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: providers,
      child: _AppServicesHost(
        realtimeService: deps.realtimeService,
        notificationService: deps.notificationService,
        locationService: deps.locationService,
        regionStore: deps.regionStore,
        widgetLocationCatalogCoordinator: deps.widgetLocationCatalogCoordinator,
        deviceLocationReporter: deps.deviceLocationReporter,
        deviceRegistration: deps.deviceRegistration,
        liveRegistration: deps.liveRegistration,
        notifyLane: deps.notifyLane,
        backgroundLocation: deps.backgroundLocation,
        locationMonitor: deps.locationMonitor,
        locationMode: deps.locationMode,
        permissionHealth: deps.permissionHealth,
        statusPage: deps.statusPage,
        onboarding: deps.onboarding,
        usageRecorder: deps.usageRecorder,
        // Rebuild MaterialApp when the language override, theme mode or
        // colour-vision setting changes (a null locale / system mode follows
        // the OS).
        //
        // Colour vision is in here because the map's style string is derived
        // from MapColors, which is now corrected: rebuilding from the root is
        // what re-derives it, which changes the memo key, which makes MapLibre
        // reload the style and every layer re-apply its paint. Without this the
        // legends would recolour and the map would not.
        child:
            Consumer4<
              LocaleController,
              ThemeController,
              ColorVisionController,
              DisplaySettings
            >(
              builder:
                  (
                    context,
                    localeController,
                    themeController,
                    _,
                    display,
                    _,
                  ) => MaterialApp.router(
                    title: 'DPIP',
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.of(
                      Brightness.light,
                      weight: display.textWeight,
                      contrast: display.contrast,
                    ),
                    darkTheme: AppTheme.of(
                      Brightness.dark,
                      weight: display.textWeight,
                      contrast: display.contrast,
                    ),
                    themeMode: themeController.mode,
                    locale: localeController.locale,
                    localeListResolutionCallback: resolveAppLocale,
                    localizationsDelegates: appLocalizationsDelegates,
                    // Home locale first, so an unmatched device language falls back to
                    // Traditional Chinese (Taiwan), not the English template.
                    supportedLocales: appSupportedLocales,
                    routerConfig: appRouter,
                    // Text size is applied here, not in the theme: this
                    // ThemeData declares only a colorScheme, and
                    // textTheme.apply(fontSizeFactor:) asserts on Material's
                    // colour-only default. Composed with the platform's own
                    // scaler rather than replacing it — a user who has already
                    // enlarged text system-wide has said something, and
                    // overwriting it would shrink the app for exactly the
                    // people who need it largest.
                    builder: (context, child) {
                      final media = MediaQuery.of(context);
                      final factor = display.textScale.factor;
                      return MediaQuery(
                        data: factor == 1.0
                            ? media
                            : media.copyWith(
                                textScaler: ComposedTextScaler(
                                  media.textScaler,
                                  factor,
                                ),
                              ),
                        // Dependencies may still use Flutter's original Material widgets.
                        // ignore: deprecated_member_use
                        child: MaterialUiCompatibilityBridge(
                          child: child ?? const SizedBox.shrink(),
                        ),
                      );
                    },
                  ),
            ),
      ),
    );
  }
}

/// Owns app-level service wiring that needs a [State]/lifecycle:
/// - the realtime spine's start/pause/resume (via [RealtimeLifecycleObserver]);
/// - registering the notification tap → route handler ([routeNotificationTap],
///   whose channel→screen table lives in `notification_routes.dart`);
/// - requesting notification permission once, after the first frame;
/// - resolving the current GPS township into the [RegionStore] so 所在地 shows
///   the real location (and the "outside the service area" state otherwise).
class _AppServicesHost extends StatefulWidget {
  const _AppServicesHost({
    required this.realtimeService,
    required this.notificationService,
    required this.locationService,
    required this.regionStore,
    required this.widgetLocationCatalogCoordinator,
    required this.deviceLocationReporter,
    required this.deviceRegistration,
    required this.liveRegistration,
    required this.notifyLane,
    required this.backgroundLocation,
    required this.locationMonitor,
    required this.locationMode,
    required this.permissionHealth,
    required this.statusPage,
    required this.onboarding,
    required this.usageRecorder,
    required this.child,
  });

  final RealtimeService realtimeService;
  final NotificationService notificationService;
  final LocationService locationService;
  final RegionStore regionStore;
  final WidgetLocationCatalogCoordinator widgetLocationCatalogCoordinator;
  final DeviceLocationReporter deviceLocationReporter;
  final DeviceRegistration? deviceRegistration;
  final NotifyReportRegistration? liveRegistration;
  final NotifyRequestLane notifyLane;
  final BackgroundLocationService backgroundLocation;
  final LocationMonitor locationMonitor;
  final LocationMode locationMode;
  final PermissionHealth permissionHealth;
  final StatusPageMonitor statusPage;
  final OnboardingStore onboarding;

  /// Counts opens, foreground time and screen visits for the year-in-review.
  final UsageRecorder usageRecorder;
  final Widget child;

  @override
  State<_AppServicesHost> createState() => _AppServicesHostState();
}

class _AppServicesHostState extends State<_AppServicesHost>
    with WidgetsBindingObserver {
  late final RealtimeLifecycleObserver _observer;

  /// Remembers the last screen filed, so a delegate notification that is not a
  /// navigation does not become a visit.
  final ScreenVisitDeduper _visits = ScreenVisitDeduper();
  bool _ready = false;
  StreamSubscription<String>? _tokenChanges;

  @override
  void initState() {
    super.initState();
    _observer = RealtimeLifecycleObserver(widget.realtimeService);
    WidgetsBinding.instance.addObserver(this);
    // A cold start is one open — but only when this launch really is in the
    // foreground. iOS also launches the process in the background (a
    // background-location relaunch, a push), and counting that would file an
    // open nobody made and run the foreground clock for however long the
    // process lives. There, the `resumed` event counts it when the user
    // actually arrives.
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      widget.usageRecorder.onForeground();
    }
    // The screen-visit history is read off the router rather than a
    // [NavigatorObserver]. The observer only sees the ROOT navigator, so the
    // five shell tabs — which move the shell's own branch navigators — were
    // never counted, and go_router builds its pages without a route name
    // anyway. The delegate notifies on every location change, tabs included;
    // [ScreenVisitDeduper] keeps the notifications from becoming visits.
    appRouter.routerDelegate.addListener(_onLocationChanged);
    // The delegate has no configuration yet at this point (the router is
    // attached below, by `MaterialApp.router`), and it only notifies when the
    // location *changes* — so the screen a launch opens on would never be
    // filed. One call after the first frame reads it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onLocationChanged();
    });

    widget.widgetLocationCatalogCoordinator.start();
    // The map tab keeps whichever overlay the session left it on, so an EEW
    // tap has to name 強震監視器 as well as the route. Same hand-off the home
    // monitor banner and the nav bar use, so the map has one way in.
    final mapCamera = context.read<MapCameraHandoff>();
    NotificationTaps.onTap = (tap) => routeNotificationTap(
      tap,
      focusMapLayer: (layerId) =>
          mapCamera.request(BaseMap.taiwanBounds, layerId: layerId),
      selectNationwide: () => widget.regionStore.select(0),
    );
    // The home-screen Widget's surface tap. Android delivers a warm tap through
    // the channel and a cold-start tap only when asked, which is what `listen`
    // does; either way the tap is stashed until `markReady` below, so it never
    // navigates a router that has not drawn a frame.
    WidgetHomeIntent.onOpen = () => appRouter.goNamed(AppRoutes.home);
    unawaited(WidgetHomeIntent.listen());
    widget.onboarding.addListener(_onOnboardingChanged);
    widget.locationMode.addListener(_onLocationModeChanged);
    _tokenChanges = widget.notificationService.tokenChanges.listen(
      (_) => _onTokenChanged(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // INFO, not DEBUG: this is the number anyone asking "why is launch slow"
      // needs, and a release log keeps DEBUG out.
      Log.info('first frame rendered ${Log.sinceStartMs} ms after start');
      StartupMarks.mark('first_frame', Log.sinceStartMs);
      // Spread the first polls so the post-first-frame burst doesn't hammer
      // the network and UI isolate at once (EEW leads; the rest follow).
      widget.realtimeService.startAll(
        stagger: const Duration(milliseconds: 250),
      );
      NotificationTaps.drainPending();
      // The iOS Settings link, including a tap that launched the app — after
      // the first frame for the same reason as the drain above.
      unawaited(
        widget.notificationService.settingsLink.listen(
          () => routeNotificationSettingsLink(
            onboardingComplete: widget.onboarding.isComplete,
          ),
        ),
      );
      WidgetHomeIntent.markReady();
      if (accountSignInOffered &&
          defaultTargetPlatform == TargetPlatform.android) {
        unawaited(_resumeSignIn());
      }
      // Permissions belong to onboarding — only run the permission-dependent
      // setup once it's complete (immediately for returning users).
      if (widget.onboarding.isComplete) _onReady();
    });
  }

  /// A sign-in answer that started the app: finish it where the user left off.
  Future<void> _resumeSignIn() async {
    if (await context.read<AccountController>().resume() && mounted) {
      unawaited(appRouter.pushNamed(AppRoutes.account));
    }
  }

  void _onOnboardingChanged() {
    if (widget.onboarding.isComplete) _onReady();
  }

  /// The location source changed. Background reporting follows it — stopped
  /// while a township is pinned by hand, armed again on the way back to the
  /// GPS; the location monitor re-places the device itself. Before onboarding
  /// completes nothing is armed yet, and [_onReady] reads the mode then.
  void _onLocationModeChanged() {
    if (!_ready) return;
    unawaited(_armBackground());
  }

  /// Runs the permission-*dependent* app setup once, after onboarding (which
  /// owns the permission *requests*). Starts the location monitor and, only if
  /// permission is already granted, resolves + arms reporting — cold launch must
  /// not re-request (a denied user can't be re-prompted and it gives false
  /// confidence; the monitor's banner is the recovery path).
  void _onReady() {
    if (_ready) return;
    _ready = true;
    widget.locationMonitor.start();
    widget.permissionHealth.start();
    widget.statusPage.start();
    // The launch's location report and registration reach the notify backend
    // before the Live Activity (iOS) or Live Update (Android) report: the
    // backend limits them per address together, and the location decides
    // where alerts go. Starting them first is not enough — the location side
    // spends up to 10 s on permission and a fix before it has anything to
    // send, while the live report's first pass runs the moment it starts and
    // would find the lane idle. So the lane holds deferred requests until this
    // launch work is done; the lane's own ordering covers everything after.
    unawaited(widget.notifyLane.holdDeferred(_startLocationIfGranted));
    // Its first pass runs on start (iOS: the first state on listen), so this
    // alone reports a device the backend already knows; the rest ride on
    // [_register].
    widget.liveRegistration?.start();
  }

  /// Files the screen on top of the router, once per arrival.
  ///
  /// The delegate notifies for rebuilds and redirects as well as navigation,
  /// and keeps notifying while the user stays put, so the name is deduped
  /// before it reaches the recorder.
  void _onLocationChanged() {
    final route = appRouter.routerDelegate.currentConfiguration;
    final name = _visits.admit(deepestRouteName(route.matches));
    if (name == null) return;
    widget.usageRecorder.recordScreen(name);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Usage is counted on `resumed` and banked on the states that really mean
    // "not in the foreground". `inactive` is deliberately not one of them: on
    // iOS it also fires for the app switcher, a system permission dialog and a
    // pulled-down notification centre, each of which would otherwise count as
    // one more open the moment the sheet is dismissed.
    switch (state) {
      case AppLifecycleState.resumed:
        widget.usageRecorder.onForeground();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        widget.usageRecorder.onBackground();
      case AppLifecycleState.inactive:
        break;
    }
    // Re-arm background reporting on resume: the Android geofence can be dropped
    // by a Play-services update / location toggle (neither fires boot), so a
    // warm foreground is the reliable re-arm point. (The monitor handles the
    // foreground reporter + town on resume.)
    if (state == AppLifecycleState.resumed && _ready) {
      _armBackground();
      _register('resume');
    }
    // Going to the background is the moment the process is most likely to be
    // killed, and the buffered log lines are exactly what would explain why.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(Log.flush());
    }
  }

  /// Resolves the current township and starts reporting — but only when
  /// foreground location is already granted. Never requests (see [_onReady]).
  Future<void> _startLocationIfGranted() async {
    // A township pinned by hand needs no permission.
    if (!widget.locationService.isManual &&
        !await widget.locationService.granted()) {
      return;
    }
    if (!mounted) return;
    // Independent of the town fix below, which can take up to 10 s cold —
    // foreground move reporting starts immediately rather than behind it.
    widget.deviceLocationReporter.start();
    final town = await widget.locationService.currentTown();
    if (!mounted) return;
    widget.regionStore.setCurrentCode(town?.code);
    // After the town fix, so the registration's position is the cached one it
    // just produced rather than a second cold GPS read. Before arming native
    // reporting, because it is the path that works without "Always": on
    // Android a changed token makes the native side report too, and whichever
    // lands second inside the server's window is refused — harmlessly: the
    // first already carried the same token and place, and a refused report
    // from here stays pending and goes again after the cool-down.
    _register('launch');
    await _armBackground();
  }

  /// A new push token reaches the server now rather than on the next move:
  /// native reporting is re-armed with it, and the registration reports it.
  /// Before onboarding finishes neither has been started, and [_onReady] does
  /// both with whatever token is stored by then.
  void _onTokenChanged() {
    if (!_ready) return;
    unawaited(_armBackground());
    _register('push token changed');
  }

  /// Asks the registration first, then the live report (Live Activity on
  /// iOS, Live Update on Android). The order is not what keeps the live
  /// report's request behind: the registration holds
  /// the lane's deferred requests from the moment it is asked until it is done
  /// (see [DeviceRegistration.ensure]), a pending location report included.
  void _register(String reason) {
    final registration = widget.deviceRegistration;
    if (registration != null) unawaited(registration.ensure(reason));
    final live = widget.liveRegistration;
    if (live != null) unawaited(live.ensure(reason));
  }

  /// Arms native background reporting when a push token exists and background
  /// ("Always") location is actually granted — on both platforms (iOS delivers
  /// zero SLC/region events without Always, so assuming it is armed is wrong).
  /// Idempotent; safe to call on every resume.
  /// Both gates below are silent to the user and each fully disables background
  /// reporting, so they are logged: the two commonest reasons a device stops
  /// reporting are a push token that never arrived and an "Always" grant the
  /// user never made, and neither leaves any other trace. The log is persisted
  /// and replayed in the in-app log page, which is where this gets diagnosed
  /// from a user's phone.
  Future<void> _armBackground() async {
    // A pinned location must not be overwritten by the GPS the moment the app
    // goes to the background — native reporting stays off while it is set.
    if (widget.locationService.isManual) {
      Log.info('background location: location set by hand — stopped');
      await widget.backgroundLocation.stop();
      return;
    }
    final token = widget.notificationService.token;
    if (token == null) {
      Log.info('background location: no push token yet — not armed');
      return;
    }
    if (!await widget.locationService.backgroundGranted()) {
      Log.info('background location: "Always" not granted — not armed');
      return;
    }
    if (!mounted) return;
    Log.info('background location: arming');
    widget.backgroundLocation.start(token);
  }

  @override
  void dispose() {
    NotificationTaps.onTap = null;
    widget.notificationService.settingsLink.stop();
    WidgetHomeIntent.reset();
    widget.onboarding.removeListener(_onOnboardingChanged);
    widget.locationMode.removeListener(_onLocationModeChanged);
    unawaited(_tokenChanges?.cancel());
    widget.liveRegistration?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    appRouter.routerDelegate.removeListener(_onLocationChanged);
    widget.widgetLocationCatalogCoordinator.dispose();
    _observer.dispose();
    widget.locationMonitor.dispose();
    widget.permissionHealth.dispose();
    widget.statusPage.dispose();
    widget.deviceLocationReporter.dispose();
    widget.realtimeService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
