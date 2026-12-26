import 'dart:async';

import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/geo/location_status.dart';
import 'package:dpip/core/geo/town/town_boundaries.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/logging/crash_sink.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

TownDirectory _dir() => TownDirectory.fromJson({
  '100': {
    'city': '臺北',
    'town': '中正',
    'lat': 25.03,
    'lng': 121.52,
    'cityLevel': '市',
    'townLevel': '區',
  },
  '970': {
    'city': '花蓮',
    'town': '花蓮',
    'lat': 23.99,
    'lng': 121.60,
    'cityLevel': '縣',
    'townLevel': '市',
  },
  // Taiwan's westernmost township — the one every coordinate west of the
  // island used to collapse onto.
  '894': {
    'city': '金門',
    'town': '烈嶼',
    'lat': 24.43,
    'lng': 118.24,
    'cityLevel': '縣',
    'townLevel': '鄉',
  },
});

void main() {
  group('a location set by hand', () {
    final town = _dir().byCode('970')!;
    LocationService manual() => LocationService(
      _dir(),
      isAvailable: () async => fail('the GPS was asked if it is available'),
      fix: () async => fail('the GPS was read'),
      lastKnown: () async => fail('the GPS cache was read'),
      // Ignored: a location that does not come from the GPS is ready however
      // the GPS stands.
      status: () async => LocationStatus.deniedForever,
      manualTown: () => town,
    );
    final pinned = (lat: town.lat, lng: town.lng);

    test('never reads the GPS, and is ready with location denied', () async {
      final service = manual();
      expect(service.isManual, isTrue);
      expect(await service.status(), LocationStatus.ready);
      expect(await service.currentTown(), town);
      expect(await service.currentFix(), pinned);
      expect(await service.lastKnownFix(), pinned);
      expect(await service.townAt(25.03, 121.52), town);
    });

    test('the position stream is the one pinned fix, and stays open', () async {
      final fixes = <GpsFix>[];
      var done = false;
      final sub = manual().positionStream().listen(
        fixes.add,
        onDone: () => done = true,
      );
      await pumpEventQueue();
      expect(fixes, [pinned]);
      expect(done, isFalse, reason: 'a finished stream reads as GPS gone');
      await sub.cancel();
    });
  });

  test('resolves the nearest township from a GPS fix', () async {
    final service = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => (lat: 25.05, lng: 121.55),
    );
    expect((await service.currentTown())?.code, '100');
  });

  test('a fix outside Taiwan resolves to no township, not the nearest one', () async {
    // The reported bug: in the US, 所在地 read 金門縣 烈嶼鄉 with 00:00 data.
    // Nearest-centroid grew monotonically westward, so every fix west of the
    // island landed on the westernmost township no matter how far away it was.
    for (final fix in [
      (lat: 37.77, lng: -122.42), // San Francisco
      (lat: 26.21, lng: 127.68), // Okinawa — nearer, but still another country
      (lat: 1.35, lng: 103.82), // Singapore
    ]) {
      final service = LocationService(
        _dir(),
        isAvailable: () async => true,
        fix: () async => fix,
      );
      expect(
        await service.currentTown(),
        isNull,
        reason: 'no township is near $fix',
      );
      expect(await service.townAt(fix.lat, fix.lng), isNull);
    }
  });

  test('without boundary data the resolution is nearest-centroid', () async {
    // Only a service built without the polygons (tests, older wiring) takes the
    // centroid path — production always loads them. It is still bounded: a
    // township 100 km away is the nearest one, not the user's.
    final service = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => (lat: 25.60, lng: 122.10),
    );
    expect((await service.currentTown())?.code, '100');
  });

  test('a fix on the water keeps the coast it is beside', () async {
    // A phone at the quay whose fix drifts offshore must still be 所在地; the
    // township it is standing in is the one whose coast is under it.
    final boundaries = TownBoundaries.fromDecoded({
      '894': {
        'b': [118.20, 24.40, 118.28, 24.44],
        'p': [
          [
            [
              118.20,
              24.40,
              118.28,
              24.40,
              118.28,
              24.44,
              118.20,
              24.44,
              118.20,
              24.40,
            ],
          ],
        ],
      },
    });
    final service = LocationService(
      _dir(),
      boundaries: Future.value(boundaries),
      isAvailable: () async => true,
      fix: () async => (lat: 24.43, lng: 118.195),
    );
    expect((await service.currentTown())?.code, '894');
  });

  test('Xiamen resolves to nothing, not to Lieyu 17 km away', () async {
    // The reported coordinate: 24.449350, 118.077110. It is outside every
    // township polygon and 10 km from the nearest Taiwanese coast, so no
    // township is named — the card shows "outside the service area" instead of
    // 金門縣 烈嶼鄉 and its weather station.
    final boundaries = TownBoundaries.fromDecoded({
      '894': {
        'b': [118.20, 24.40, 118.28, 24.44],
        'p': [
          [
            [
              118.20,
              24.40,
              118.28,
              24.40,
              118.28,
              24.44,
              118.20,
              24.44,
              118.20,
              24.40,
            ],
          ],
        ],
      },
    });
    final service = LocationService(
      _dir(),
      boundaries: Future.value(boundaries),
      isAvailable: () async => true,
      fix: () async => (lat: 24.449350, lng: 118.077110),
    );
    expect(await service.currentTown(), isNull);
    expect(await service.townAt(24.449350, 118.077110), isNull);
    // 8 km out on the same bearing: still no coast within 5 km.
    expect(await service.townAt(24.43, 118.13), isNull);
  });

  test('null when location is unavailable (services off / denied)', () async {
    final service = LocationService(
      _dir(),
      isAvailable: () async => false,
      fix: () async => (lat: 25.05, lng: 121.55),
    );
    expect(await service.currentTown(), isNull);
  });

  test('null when no fix could be obtained', () async {
    final service = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => null,
    );
    expect(await service.currentTown(), isNull);
  });

  test('a fix error degrades to null, never throws', () async {
    final service = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => throw Exception('gps timeout'),
    );
    expect(await service.currentTown(), isNull);
  });

  test('lastKnownFix serves the cached fix without a live read', () async {
    var liveReads = 0;
    final service = LocationService(
      _dir(),
      lastKnown: () async => (lat: 25.05, lng: 121.55),
      fix: () async {
        liveReads++;
        return (lat: 25.05, lng: 121.55);
      },
    );
    expect(await service.lastKnownFix(), (lat: 25.05, lng: 121.55));
    expect(liveReads, 0, reason: 'the live read must not run');
  });

  test('lastKnownFix is null when no cached fix exists', () async {
    final service = LocationService(
      _dir(),
      lastKnown: () async => null,
      fix: () async => (lat: 25.05, lng: 121.55),
    );
    expect(await service.lastKnownFix(), isNull);
  });

  test('a lastKnownFix fault degrades to null, never throws', () async {
    final sink = _Sink();
    Log.crashSink = sink;
    addTearDown(() => Log.crashSink = null);
    final service = LocationService(
      _dir(),
      lastKnown: () async => throw Exception('platform fault'),
    );
    expect(await service.lastKnownFix(), isNull);
    expect(sink.handled, hasLength(1));
  });

  test('a refused last-known fix is null and not a crash report', () async {
    final sink = _Sink();
    Log.crashSink = sink;
    addTearDown(() => Log.crashSink = null);
    final denied = LocationService(
      _dir(),
      lastKnown: () async => throw const PermissionDeniedException(
        "User denied permissions to access the device's location.",
      ),
    );
    expect(await denied.lastKnownFix(), isNull);
    final off = LocationService(
      _dir(),
      lastKnown: () async => throw const LocationServiceDisabledException(),
    );
    expect(await off.lastKnownFix(), isNull);
    final live = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => throw const LocationServiceDisabledException(),
    );
    expect(await live.currentFix(), isNull);
    expect(await live.currentTown(), isNull);
    expect(sink.handled, isEmpty);
  });

  test('a GPS timeout is a null fix, not a crash', () async {
    final service = LocationService(
      _dir(),
      isAvailable: () async => true,
      fix: () async => throw TimeoutException('gps'),
    );
    expect(await service.currentTown(), isNull);
    expect(await service.currentFix(), isNull);
  });

  test('townAt uses the polygons, and refuses a fix it cannot place', () async {
    final boundaries = TownBoundaries.fromDecoded({
      '100': {
        'b': [121.5, 25.0, 121.6, 25.1],
        'p': [
          [
            [121.5, 25.0, 121.6, 25.0, 121.6, 25.1, 121.5, 25.1, 121.5, 25.0],
          ],
        ],
      },
      'missing': {
        'b': [120.0, 20.0, 120.1, 20.1],
        'p': [
          [
            [120.0, 20.0, 120.1, 20.0, 120.1, 20.1, 120.0, 20.1, 120.0, 20.0],
          ],
        ],
      },
    });
    final service = LocationService(
      _dir(),
      boundaries: Future.value(boundaries),
    );
    expect((await service.townAt(25.05, 121.55))?.code, '100');
    expect(await service.townAt(20.05, 120.05), isNull);
    // Hualien is outside both squares this fixture has and farther than the
    // coast limit from either — the fix is refused rather than mapped to the
    // nearest township in the directory, which is what used to name Kinmen
    // for a user in the US.
    expect(await service.townAt(23.99, 121.60), isNull);

    final nearest = LocationService(_dir());
    expect((await nearest.townAt(25.05, 121.55))?.code, '100');
  });

  _platformCases();
}

/// The default geolocator seams. `Platform` stays whatever this host is;
/// the plugin instance is the seam the service already calls.
void _platformCases() {
  group('default geolocator', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    const settingsChannel = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    late GeolocatorPlatform original;
    late _FakeGeolocator geo;

    setUp(() {
      original = GeolocatorPlatform.instance;
      geo = _FakeGeolocator();
      GeolocatorPlatform.instance = geo;
    });

    tearDown(() {
      GeolocatorPlatform.instance = original;
      messenger.setMockMethodCallHandler(settingsChannel, null);
      unawaited(geo.statuses.close());
      unawaited(geo.positions.close());
    });

    LocationService service() => LocationService(_dir());

    Position fresh() => _position(DateTime.now());
    Position stale() =>
        _position(DateTime.now().subtract(const Duration(minutes: 11)));
    Position future() =>
        _position(DateTime.now().add(const Duration(minutes: 1)));

    test('status follows services and the permission the OS reports', () async {
      geo.services = false;
      expect(await service().status(), LocationStatus.serviceOff);

      geo.services = true;
      for (final (permission, status) in <(LocationPermission, LocationStatus)>[
        (LocationPermission.always, LocationStatus.ready),
        (LocationPermission.whileInUse, LocationStatus.whileInUseOnly),
        (LocationPermission.deniedForever, LocationStatus.deniedForever),
        (LocationPermission.denied, LocationStatus.denied),
        (LocationPermission.unableToDetermine, LocationStatus.denied),
      ]) {
        geo.permission = permission;
        expect(await service().status(), status);
      }

      geo.throwServices = true;
      expect(await service().status(), LocationStatus.denied);
    });

    test(
      'currentFix prefers a fresh cache and falls through otherwise',
      () async {
        geo
          ..services = true
          ..permission = LocationPermission.whileInUse
          ..lastKnown = fresh();
        expect(await service().currentFix(), (lat: 25.05, lng: 121.55));
        expect(geo.currentCalls, 0);

        geo
          ..lastKnown = stale()
          ..current = _position(
            DateTime.now(),
            latitude: 23.99,
            longitude: 121.6,
          );
        expect(await service().currentFix(), (lat: 23.99, lng: 121.6));
        expect(geo.currentCalls, 1);

        geo
          ..lastKnown = future()
          ..currentCalls = 0;
        expect(await service().currentFix(), (lat: 23.99, lng: 121.6));
        expect(geo.currentCalls, 1);

        geo.lastKnown = null;
        await service().currentFix();
        expect(geo.currentCalls, 2);

        geo.services = false;
        expect(await service().currentFix(), isNull);

        geo
          ..services = true
          ..permission = LocationPermission.denied;
        expect(await service().currentFix(), isNull);

        geo
          ..permission = LocationPermission.always
          ..currentError = TimeoutException('gps');
        expect(await service().currentFix(), isNull);

        geo.currentError = StateError('gps');
        expect(await service().currentFix(), isNull);
      },
    );

    test('permission requests, grants and the settings fallback', () async {
      final location = service();
      geo.permission = LocationPermission.deniedForever;
      expect(
        await location.requestPermission(),
        PermissionOutcome.needsSettings,
      );

      geo
        ..permission = LocationPermission.denied
        ..afterRequest = LocationPermission.whileInUse;
      expect(await location.requestPermission(), PermissionOutcome.granted);

      geo
        ..permission = LocationPermission.denied
        ..afterRequest = LocationPermission.denied;
      expect(await location.requestPermission(), PermissionOutcome.denied);

      geo
        ..permission = LocationPermission.denied
        ..afterRequest = LocationPermission.deniedForever;
      expect(
        await location.requestPermission(),
        PermissionOutcome.needsSettings,
      );

      geo
        ..permission = LocationPermission.always
        ..afterRequest = null;
      expect(await location.requestPermission(), PermissionOutcome.granted);

      geo.throwRequest = true;
      geo.permission = LocationPermission.denied;
      expect(await location.requestPermission(), PermissionOutcome.denied);
      geo.throwRequest = false;

      geo.permission = LocationPermission.whileInUse;
      expect(await location.granted(), isTrue);
      expect(await location.backgroundGranted(), isFalse);
      geo.permission = LocationPermission.always;
      expect(await location.backgroundGranted(), isTrue);
      geo.checkError = StateError('permission');
      expect(await location.granted(), isFalse);
      expect(await location.backgroundGranted(), isFalse);
      geo.checkError = null;

      messenger.setMockMethodCallHandler(settingsChannel, (call) async {
        expect(call.method, 'openAppSettings');
        return true;
      });
      expect(await location.openSettings(), isTrue);
      messenger.setMockMethodCallHandler(settingsChannel, (call) async {
        throw PlatformException(code: 'settings');
      });
      expect(await location.openSettings(), isFalse);
    });

    group('requestBackground', () {
      late List<String> asked;
      late ph.PermissionStatus answer;

      setUp(() {
        asked = [];
        answer = ph.PermissionStatus.granted;
      });

      // Records each in-app "Always" request and lands it on [answer], the way
      // the OS would.
      LocationService location() => LocationService(
        _dir(),
        requestAlways: () async {
          asked.add('always');
          if (answer == ph.PermissionStatus.granted) {
            geo.permission = LocationPermission.always;
          }
          return answer;
        },
      );

      test('already Always asks nothing', () async {
        geo.permission = LocationPermission.always;
        expect(await location().requestBackground(), PermissionOutcome.granted);
        expect(asked, isEmpty);
      });

      test('a permanent refusal goes straight to Settings', () async {
        geo.permission = LocationPermission.deniedForever;
        expect(
          await location().requestBackground(),
          PermissionOutcome.needsSettings,
        );
        expect(asked, isEmpty);
      });

      test(
        'While Using is upgraded in the app, not through Settings',
        () async {
          geo.permission = LocationPermission.whileInUse;
          expect(
            await location().requestBackground(),
            PermissionOutcome.granted,
          );
          expect(asked, ['always']);
        },
      );

      test('keeping While Using after the prompt means Settings', () async {
        geo.permission = LocationPermission.whileInUse;
        for (final refused in [
          ph.PermissionStatus.permanentlyDenied,
          ph.PermissionStatus.denied,
          ph.PermissionStatus.limited,
        ]) {
          answer = refused;
          expect(
            await location().requestBackground(),
            PermissionOutcome.needsSettings,
            reason: '$refused',
          );
        }
      });

      test('a restricted device is not sent to Settings', () async {
        geo.permission = LocationPermission.whileInUse;
        answer = ph.PermissionStatus.restricted;
        expect(await location().requestBackground(), PermissionOutcome.denied);
      });

      test('foreground is requested first, on its own', () async {
        geo
          ..permission = LocationPermission.denied
          ..afterRequest = LocationPermission.whileInUse;
        expect(await location().requestBackground(), PermissionOutcome.granted);
        expect(geo.requestCalls, 1);
        expect(asked, ['always']);
      });

      test('a refused foreground stops before asking for Always', () async {
        geo
          ..permission = LocationPermission.denied
          ..afterRequest = LocationPermission.denied;
        expect(await location().requestBackground(), PermissionOutcome.denied);
        geo
          ..permission = LocationPermission.denied
          ..afterRequest = LocationPermission.deniedForever;
        expect(
          await location().requestBackground(),
          PermissionOutcome.needsSettings,
        );
        expect(asked, isEmpty);
      });

      test('a foreground grant that already is Always stops there', () async {
        // Android 9 and older: one location permission, no background split.
        geo
          ..permission = LocationPermission.denied
          ..afterRequest = LocationPermission.always;
        expect(await location().requestBackground(), PermissionOutcome.granted);
        expect(asked, isEmpty);
      });

      test('a failing plugin is a refusal, not a crash', () async {
        geo.permission = LocationPermission.whileInUse;
        final failing = LocationService(
          _dir(),
          requestAlways: () async => throw StateError('plugin'),
        );
        expect(await failing.requestBackground(), PermissionOutcome.denied);
        geo.checkError = StateError('permission');
        expect(await location().requestBackground(), PermissionOutcome.denied);
      });
    });

    test('service and position streams forward the plugin', () async {
      final location = service();
      final services = location.serviceEnabledStream().take(2).toList();
      geo.statuses.add(ServiceStatus.enabled);
      geo.statuses.add(ServiceStatus.disabled);
      expect(await services, [true, false]);

      final fixes = location
          .positionStream(distanceFilterMeters: 10)
          .take(1)
          .toList();
      geo.positions.add(
        _position(DateTime.now(), latitude: 23.5, longitude: 121.1),
      );
      expect(await fixes, [(lat: 23.5, lng: 121.1)]);
    });
  });
}

class _Sink implements CrashSink {
  final handled = <Object>[];

  @override
  void report(
    Object error,
    StackTrace stackTrace, {
    String? context,
    bool fatal = false,
  }) {
    handled.add(error);
  }
}

class _FakeGeolocator extends GeolocatorPlatform {
  bool services = true;
  bool throwServices = false;
  bool throwRequest = false;
  LocationPermission permission = LocationPermission.denied;
  LocationPermission? afterRequest;
  Object? checkError;
  Object? currentError;
  Position? lastKnown;
  Position? current;
  int currentCalls = 0;
  int requestCalls = 0;
  final statuses = StreamController<ServiceStatus>();
  final positions = StreamController<Position>();

  @override
  Future<bool> isLocationServiceEnabled() async {
    if (throwServices) throw StateError('services');
    return services;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    final error = checkError;
    if (error != null) throw error;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    if (throwRequest) throw StateError('request');
    final next = afterRequest;
    if (next != null) permission = next;
    return permission;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => lastKnown;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    currentCalls++;
    final error = currentError;
    if (error != null) throw error;
    return current ?? _position(DateTime.now());
  }

  @override
  Stream<ServiceStatus> getServiceStatusStream() => statuses.stream;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      positions.stream;
}

Position _position(
  DateTime timestamp, {
  double latitude = 25.05,
  double longitude = 121.55,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: timestamp,
  accuracy: 1,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);
