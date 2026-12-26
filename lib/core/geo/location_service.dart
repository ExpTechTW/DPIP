import 'dart:async';
import 'dart:io';

import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town/town.dart';
import 'package:dpip/core/geo/town/town_boundaries.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

/// A GPS coordinate fix in decimal degrees.
typedef GpsFix = ({double lat, double lng});

/// Whether [error] is a user who turned location off or denied the permission.
///
/// Geolocator raises these instead of returning an empty fix. Callers already
/// treat that as "no location". Filing it as a crash report makes a phone with
/// location off look broken.
bool isLocationRefusal(Object error) =>
    error is LocationServiceDisabledException ||
    error is PermissionDeniedException;

/// Resolves the device's current township from GPS.
///
/// Wraps `geolocator` (native `CLLocationManager` / `FusedLocationProvider`).
/// The availability check and the position fetch are injectable seams, so the
/// resolution is unit-testable without the platform. A fix resolves by exact
/// **point-in-polygon** ([TownBoundaries]), then the nearest **coastline** within
/// a few km for a fix that drifted onto the water. [currentTown] returns null
/// whenever a fix can't be had (services off, permission denied, timeout) — the
/// caller then shows the "outside the service area" state and keeps the last
/// known region. A fix nowhere near Taiwan (the user is abroad) resolves to null
/// the same way, so a Taiwanese township is never named for a place on the other
/// side of the Pacific.
class LocationService {
  LocationService(
    this._directory, {
    this._boundaries,
    Future<bool> Function()? isAvailable,
    Future<GpsFix?> Function()? fix,
    Future<GpsFix?> Function()? lastKnown,
    Future<LocationStatus> Function()? status,
    Future<ph.PermissionStatus> Function()? requestAlways,
    Town? Function()? manualTown,
  }) : _manualTown = manualTown ?? _noManualTown,
       _isAvailable = isAvailable ?? _geolocatorAvailable,
       _fix = fix ?? _geolocatorFix,
       _lastKnownFix = lastKnown ?? _geolocatorLastKnown,
       _status = status ?? _geolocatorStatus,
       _requestAlways = requestAlways ?? _platformRequestAlways;

  final TownDirectory _directory;

  /// Township boundary polygons for exact point-in-polygon resolution, loaded
  /// in the background (nullable / may still be pending — see [_resolve]).
  final Future<TownBoundaries>? _boundaries;

  final Future<bool> Function() _isAvailable;
  final Future<GpsFix?> Function() _fix;
  final Future<GpsFix?> Function() _lastKnownFix;
  final Future<LocationStatus> Function() _status;

  /// Asks the platform to upgrade "While Using" to "Always" — see
  /// [requestBackground].
  final Future<ph.PermissionStatus> Function() _requestAlways;

  /// The township the user pinned by hand (`LocationMode`), read on every
  /// call; null while the location comes from the device.
  ///
  /// While it is set this service never touches the GPS: every fix, the
  /// position stream and the current township are the pinned one, and the
  /// status is [LocationStatus.ready] — a GPS that is off or denied is not a
  /// problem for a location that does not come from it. The permission
  /// queries ([granted], [backgroundGranted]) still answer for the device.
  final Town? Function() _manualTown;

  static Town? _noManualTown() => null;

  /// Whether the location is pinned by hand rather than read from the device.
  bool get isManual => _manualTown() != null;

  /// The combined location-availability [LocationStatus] (services + permission).
  /// Never throws — a fault degrades to [LocationStatus.denied].
  Future<LocationStatus> status() async {
    if (isManual) return LocationStatus.ready;
    try {
      return await _status();
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'location status');
      return LocationStatus.denied;
    }
  }

  /// Emits `true`/`false` when the OS location services are toggled on/off — the
  /// signal used to recover a dead position stream and refresh the status.
  Stream<bool> serviceEnabledStream() => Geolocator.getServiceStatusStream()
      .map((s) => s == ServiceStatus.enabled);

  /// Opens the system app-settings so the user can grant a permission that can't
  /// be requested in-app any more (permanently denied, or an "Always" upgrade
  /// the system has already offered once). Best-effort.
  Future<bool> openSettings() async {
    Log.info('permission: opening app settings');
    return openAppSettingsPage();
  }

  /// Requests **foreground** location permission (call from a screen, after
  /// explaining why).
  ///
  /// Reports what happened rather than opening Settings itself. It used to
  /// jump straight there on a permanent denial, which drops the user into a
  /// system screen with no idea why they are looking at it — the caller can
  /// explain first now. Never throws.
  Future<PermissionOutcome> requestPermission() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) {
        return PermissionOutcome.needsSettings;
      }
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      Log.info('permission: location request -> $permission');
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        return PermissionOutcome.granted;
      }
      // A refusal at the prompt turns into a permanent one on both platforms:
      // iOS never asks twice, and Android stops after the second refusal.
      return permission == LocationPermission.deniedForever
          ? PermissionOutcome.needsSettings
          : PermissionOutcome.denied;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'requestPermission');
      return PermissionOutcome.denied;
    }
  }

  /// Whether any location permission (while-in-use or Always) is granted. Never
  /// throws.
  Future<bool> granted() async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'granted');
      return false;
    }
  }

  /// Whether background ("Always") location is granted — the precondition for
  /// native background reporting. On Android the background geofence can't fetch
  /// a fix (or prompt) with only "while in use", so callers must gate on this.
  /// Never throws.
  Future<bool> backgroundGranted() async {
    try {
      return await Geolocator.checkPermission() == LocationPermission.always;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'backgroundGranted');
      return false;
    }
  }

  /// Escalates to background ("Always") permission, in the app wherever the
  /// platform allows it.
  ///
  /// Foreground comes first and as its **own** request: Android 11+ ignores a
  /// request that bundles the two, and iOS only offers "Always" as an upgrade
  /// of "While Using". When foreground is missing, this asks for that and
  /// stops unless it lands.
  ///
  /// The upgrade is not geolocator's `requestPermission`. That call returns the
  /// current status untouched on iOS once anything has been decided — it never
  /// reaches `requestAlwaysAuthorization` — and on Android it puts the
  /// background permission in the same batch as the foreground ones. Either
  /// way the user was sent to Settings for a grant the system would have
  /// offered in place. [_requestAlways] does it properly per platform (see
  /// [_platformRequestAlways]): iOS shows its one-time "Change to Always
  /// Allow" prompt, Android 11+ opens its own background-location page and
  /// reports what the user picked there.
  ///
  /// Anything short of "Always" afterwards means the system will not ask
  /// again — iOS offers the upgrade once per install, Android 11+ has just
  /// shown its only screen for it — so it reports [PermissionOutcome.
  /// needsSettings] and the caller explains before sending anyone there. A
  /// restricted device (parental controls, a management profile) is
  /// [PermissionOutcome.denied]: Settings would not let the user change it
  /// either. Never throws.
  Future<PermissionOutcome> requestBackground() async {
    try {
      final current = await Geolocator.checkPermission();
      Log.info('permission: background location, current = $current');
      if (current == LocationPermission.always) {
        return PermissionOutcome.granted;
      }
      if (current == LocationPermission.deniedForever) {
        return PermissionOutcome.needsSettings;
      }
      if (current != LocationPermission.whileInUse) {
        final foreground = await requestPermission();
        if (foreground != PermissionOutcome.granted) return foreground;
        // Android ≤9 has no separate background permission: the foreground
        // grant already is "Always".
        if (await backgroundGranted()) return PermissionOutcome.granted;
      }
      final answer = await _requestAlways();
      Log.info('permission: background location request -> ${answer.name}');
      return switch (answer) {
        ph.PermissionStatus.granted => PermissionOutcome.granted,
        ph.PermissionStatus.restricted => PermissionOutcome.denied,
        _ => PermissionOutcome.needsSettings,
      };
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'requestBackground');
      return PermissionOutcome.denied;
    }
  }

  /// The platform's own "upgrade to Always" request.
  ///
  /// **Android:** `permission_handler`'s `locationAlways`, which asks for
  /// `ACCESS_BACKGROUND_LOCATION` alone — on Android 11+ the system answers
  /// with its location-permission page, and the result comes back when the
  /// user returns from it.
  ///
  /// **iOS:** the background-location plugin, *not* `permission_handler`. Its
  /// `locationAlways` creates a fresh `CLLocationManager` per request, and
  /// Core Location reports the current status to a new manager straight away;
  /// the plugin reads that "While Using" as the answer and returns `denied`
  /// within milliseconds, while the prompt is still on screen (its own source
  /// calls this out in `LocationPermissionStrategy.m`, and
  /// Baseflow/flutter-permission-handler#1211 measured it). Under Swift
  /// Package Manager it is also only compiled in when the package manifest
  /// finds `NSLocationAlwaysAndWhenInUseUsageDescription` in an Info.plist it
  /// locates from the build's working directory — a build started from
  /// Xcode.app has `/` there and gets a strategy that always answers denied.
  /// The app's plugin asks on the long-lived manager that already monitors in
  /// the background and waits for the user's actual choice.
  static Future<ph.PermissionStatus> _platformRequestAlways() async {
    if (!Platform.isIOS) return ph.Permission.locationAlways.request();
    return switch (await BackgroundLocationService.requestAlways()) {
      'always' => ph.PermissionStatus.granted,
      'restricted' => ph.PermissionStatus.restricted,
      // "Keep Only While Using", or a prompt iOS will not show a second time.
      'whenInUse' || 'denied' => ph.PermissionStatus.permanentlyDenied,
      _ => ph.PermissionStatus.denied,
    };
  }

  /// A distance-filtered stream of GPS fixes — each emission is a move of at
  /// least [distanceFilterMeters], which is exactly the trigger for a device-
  /// location report (see `DeviceLocationReporter`). Foreground only.
  ///
  /// While the location is pinned by hand it is one fix, the pinned township's
  /// [manualFix], on a stream that stays open: a pinned location never moves,
  /// and a stream that finished would read as location services going away.
  Stream<GpsFix> positionStream({int distanceFilterMeters = 250}) {
    final manual = _manualTown();
    if (manual != null) {
      return Stream<GpsFix>.multi((controller) async {
        controller.add(await manualFix(manual));
      });
    }
    return _devicePositions(distanceFilterMeters);
  }

  Stream<GpsFix> _devicePositions(int distanceFilterMeters) =>
      Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: distanceFilterMeters,
        ),
      ).map((position) => (lat: position.latitude, lng: position.longitude));

  /// Best-effort current fix: a cached position if it's fresh enough
  /// ([_maxLastKnownAge] — which the OS may have derived from network/Wi-Fi
  /// rather than GPS), else a medium-accuracy live read. Never throws; null
  /// when location is unavailable/denied or no position could be resolved.
  Future<GpsFix?> currentFix() async {
    final manual = _manualTown();
    if (manual != null) return manualFix(manual);
    try {
      if (!await _isAvailable()) return null;
      return await _fix();
    } on TimeoutException {
      Log.warning('GPS fix timed out — no current location available');
      return null;
    } catch (error, stackTrace) {
      if (isLocationRefusal(error)) {
        Log.warning('GPS fix unavailable: location is off or denied');
        return null;
      }
      Log.handle(error, stackTrace, 'GPS fix');
      return null;
    }
  }

  /// The most recent cached fix if it's fresh enough ([_maxLastKnownAge]),
  /// else null — never a live read, so it returns immediately.
  ///
  /// For surfaces that must frame instantly (the home backdrop) and would
  /// otherwise wait out a GPS timeout: on a simulator with no location the
  /// cached fix is null, so it can fall back to the nationwide view right away
  /// instead of holding the previous frame for the live-read window.
  Future<GpsFix?> lastKnownFix() async {
    final manual = _manualTown();
    if (manual != null) return manualFix(manual);
    try {
      return await _lastKnownFix();
    } catch (error, stackTrace) {
      if (isLocationRefusal(error)) {
        Log.warning(
          'last-known GPS fix unavailable: location is off or denied',
        );
        return null;
      }
      Log.handle(error, stackTrace, 'last-known GPS fix');
      return null;
    }
  }

  /// The current township from GPS, or null if unavailable / no fix; the
  /// pinned township while the location is set by hand.
  Future<Town?> currentTown() async {
    final manual = _manualTown();
    if (manual != null) return manual;
    try {
      if (!await _isAvailable()) return null;
      final fix = await _fix();
      if (fix == null) return null;
      return await _resolve(fix.lat, fix.lng);
    } on TimeoutException {
      // No fix within the window (indoors, moving, or a simulator with no set
      // location) is a normal outcome, not an error — don't forward routine "no
      // fix" to crash reporting; the caller keeps the last known region.
      Log.warning('GPS fix timed out — no current location available');
      return null;
    } catch (error, stackTrace) {
      if (isLocationRefusal(error)) {
        Log.warning('GPS fix unavailable: location is off or denied');
        return null;
      }
      Log.handle(error, stackTrace, 'GPS fix');
      return null;
    }
  }

  /// The township containing ([lat], [lng]) — for callers that already hold a
  /// fix (the foreground position stream) and must not pay for another one.
  ///
  /// While the location is pinned by hand every fix is the pinned township's,
  /// so this is that township without a lookup.
  Future<Town?> townAt(double lat, double lng) async =>
      _manualTown() ?? await _resolve(lat, lng);

  /// The point reported for [town] while the location is pinned to it: a
  /// point inside the township with [_manualMarginDeg] of it on every side.
  ///
  /// Not simply the directory's point for the township. The server places a
  /// device by the coordinates it reports, and the directory point of
  /// 屏東縣瑪家鄉 lies inside 內埔鄉 — reporting it would pin the user's
  /// alerts to the neighbouring township. The margin keeps the point clear of
  /// a border the server's polygons may draw a little differently. Searched
  /// outward from the directory point, once per township; the directory
  /// point itself when there are no boundaries to test against.
  Future<GpsFix> manualFix(Town town) async {
    final cached = _manualFixes[town.code];
    if (cached != null) return cached;
    final boundaries = _boundaries;
    final GpsFix fix = boundaries == null
        ? (lat: town.lat, lng: town.lng)
        : _interiorPoint(await boundaries, town);
    return _manualFixes[town.code] = fix;
  }

  final Map<String, GpsFix> _manualFixes = {};

  /// Clearance from the township's border for [manualFix], about 500 m.
  static const double _manualMarginDeg = 0.005;

  /// Spacing of the points [manualFix] tries, about 200 m.
  static const double _manualStepDeg = 0.002;

  /// How many rings of points [manualFix] tries around the directory point,
  /// about 10 km out.
  static const int _manualRings = 50;

  static GpsFix _interiorPoint(TownBoundaries boundaries, Town town) {
    bool inside(double lat, double lng) =>
        boundaries.codeAt(lat, lng) == town.code;
    bool clear(double lat, double lng) =>
        inside(lat, lng) &&
        inside(lat + _manualMarginDeg, lng) &&
        inside(lat - _manualMarginDeg, lng) &&
        inside(lat, lng + _manualMarginDeg) &&
        inside(lat, lng - _manualMarginDeg);
    // Clear of the border first; failing that (a township narrower than the
    // margin), anywhere inside it.
    for (final accept in [clear, inside]) {
      if (accept(town.lat, town.lng)) return (lat: town.lat, lng: town.lng);
      for (var ring = 1; ring <= _manualRings; ring++) {
        for (var dy = -ring; dy <= ring; dy++) {
          for (var dx = -ring; dx <= ring; dx++) {
            if (dx.abs() != ring && dy.abs() != ring) continue;
            final lat = town.lat + dy * _manualStepDeg;
            final lng = town.lng + dx * _manualStepDeg;
            if (accept(lat, lng)) return (lat: lat, lng: lng);
          }
        }
      }
    }
    Log.warning('location mode: no point found inside ${town.code}');
    return (lat: town.lat, lng: town.lng);
  }

  /// How far off the coast a fix may be and still belong to the township it is
  /// beside — a phone on a pier whose fix drifts offshore, a boat at the quay.
  /// Past this the app says it cannot place the user rather than naming a
  /// township they are not in: Xiamen's waterfront is 10 km from Lieyu's coast
  /// by the boundary data and the rest of the Fujian coast near Kinmen and Matsu
  /// is 8 km or more, so no fix of the user's own position can reach them.
  static const double _coastKm = 5;

  /// Resolves ([lat], [lng]) to a township: exact point-in-polygon, else the
  /// township whose coast is within [_coastKm]. A fix that is neither — another
  /// country, the open sea — resolves to null, because the nearest township to a
  /// point on the other side of the planet is not where the user is.
  ///
  /// Only a service built without boundary data falls back to nearest-centroid;
  /// production always has them (see `bootstrap.dart`).
  Future<Town?> _resolve(double lat, double lng) async {
    final boundaries = _boundaries;
    if (boundaries == null) return _directory.nearest(lat, lng);
    final loaded = await boundaries;
    final code =
        loaded.codeAt(lat, lng) ?? loaded.codeNearCoast(lat, lng, _coastKm);
    return _directory.byCode(code);
  }

  static Future<bool> _geolocatorAvailable() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  static Future<GpsFix?> _geolocatorLastKnown() async {
    final cached = await Geolocator.getLastKnownPosition();
    if (cached != null && _isFresh(cached.timestamp)) {
      return (lat: cached.latitude, lng: cached.longitude);
    }
    return null;
  }

  static Future<LocationStatus> _geolocatorStatus() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationStatus.serviceOff;
    }
    return switch (await Geolocator.checkPermission()) {
      LocationPermission.always => LocationStatus.ready,
      LocationPermission.whileInUse => LocationStatus.whileInUseOnly,
      LocationPermission.deniedForever => LocationStatus.deniedForever,
      LocationPermission.denied ||
      LocationPermission.unableToDetermine => LocationStatus.denied,
    };
  }

  /// How old a cached OS fix may be and still stand in for a live one. The
  /// cached fix is only a head start on the first frame, so it has to be recent
  /// enough that it still describes where the user *is*: an hours-old fix from
  /// another county would name the wrong 所在地, which for a disaster app means
  /// showing someone another region's hazards.
  static const Duration _maxLastKnownAge = Duration(minutes: 10);

  static Future<GpsFix?> _geolocatorFix() async {
    final cached = await Geolocator.getLastKnownPosition();
    if (cached != null && _isFresh(cached.timestamp)) {
      return (lat: cached.latitude, lng: cached.longitude);
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return (lat: position.latitude, lng: position.longitude);
  }

  /// Whether a cached fix is recent enough to answer with instead of asking
  /// the GPS again.
  ///
  /// The stamp comes from the OS (`CLLocation.timestamp` / `Location.getTime`)
  /// and is therefore in **device** time, while the comparison wants
  /// calibrated time — subtracting one from the other measures the clock
  /// offset as well as the age. So the device stamp is re-expressed first.
  ///
  /// Two clocks, and neither is right in every case: a clock set *forward*
  /// after a good fix ages it out (a wasted 10-second request), a clock set
  /// *back* keeps an arbitrarily old fix alive. Taking the **larger** of the
  /// two ages fails toward stale, which for the reading that decides whose
  /// hazards a user is shown is the only safe direction.
  ///
  /// A negative age — a stamp from the future — is never fresh. It is not a
  /// young fix; it is a clock disagreement, and accepting it is how a fix of
  /// any age passes. Same convention as `staleness.dart`.
  static bool _isFresh(DateTime timestamp) {
    final calibrated = AppTime.utc.difference(AppTime.fromDevice(timestamp));
    // wall-clock: the fix's age by the clock that stamped it, kept beside the
    // calibrated age on purpose (see above).
    final byDevice = DateTime.now().toUtc().difference(timestamp.toUtc());
    if (calibrated.isNegative || byDevice.isNegative) return false;
    final age = calibrated > byDevice ? calibrated : byDevice;
    return age <= _maxLastKnownAge;
  }
}
