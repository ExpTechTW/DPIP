/// Getting Bluetooth ready for the radio: runtime permissions, then a usable
/// adapter.
///
/// `meshtastic_flutter`'s own `initialize()` requests all four permissions in
/// a chain and throws on the first denial — with no way to tell a one-off
/// denial from a permanently-denied one. So this requests the permissions
/// itself first and maps a denial to a typed [PermissionDeniedFailure].
library;

import 'dart:async';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/meshtastic/data/meshtastic_mapping.dart';
import 'package:dpip/core/platform/device/device_info.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_blue_plus/flutter_blue_plus.dart'
    show BluetoothAdapterState, FlutterBluePlus;
import 'package:permission_handler/permission_handler.dart' as ph;

/// Prepares the phone's Bluetooth for a scan or a connect.
class MeshBluetoothSetup {
  MeshBluetoothSetup({
    required this._bluetoothSupported,
    required this._adapterStates,
    required this._adapterTimeout,
  });

  /// Test seams; null asks the platform.
  final Future<bool> Function()? _bluetoothSupported;
  final Stream<BluetoothAdapterState>? _adapterStates;
  final Duration _adapterTimeout;

  bool _initialized = false;
  int? _cachedSdk;

  /// Asks for the permissions and waits for the adapter. Idempotent: once
  /// everything was ready, a later call returns at once.
  Future<Result<void>> prepare() async {
    if (_initialized) return const Ok(null);
    Log.debug('meshtastic initialize: requesting permissions');
    try {
      final denied = await _ensurePermissions();
      if (denied != null) {
        Log.warning(
          'meshtastic initialize: ${denied.permission} denied'
          '${denied.permanent ? ' (permanent)' : ''}',
        );
        return Err(
          PermissionDeniedFailure(
            denied.permanent
                ? '${denied.permission} is permanently denied — enable it '
                      'in system settings, then scan again'
                : '${denied.permission} was denied — allow it and scan again',
          ),
        );
      }
      // Never call the package's own `initialize()`: it re-requests all four
      // Android permissions, and on iOS `permission_handler` hardcodes
      // bluetoothConnect/bluetoothScan as permanently denied, so it always
      // throws there. Permissions are handled above; do its remaining
      // environment checks here.
      final supported =
          await (_bluetoothSupported?.call() ?? FlutterBluePlus.isSupported);
      if (!supported) {
        Log.warning('meshtastic initialize: bluetooth not supported');
        return const Err(
          UnexpectedFailure('Bluetooth is not supported on this device'),
        );
      }
      final adapter = await _ensureAdapterReady();
      if (adapter != null) return Err(adapter);
      _initialized = true;
      Log.info('meshtastic initialize: ready');
      return const Ok(null);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic initialize');
      return Err(meshtasticFailure(error));
    }
  }

  /// Requests the runtime permissions the radio needs, one at a time, so a
  /// denial (or a permanent denial) is attributed precisely instead of the
  /// package's blanket throw. Returns the first un-granted permission, or
  /// `null`.
  ///
  /// **Android only.** Which permissions are runtime permissions depends on
  /// the API level, and asking for the wrong ones fails in ways the user
  /// cannot fix:
  ///
  /// - API 31+: `BLUETOOTH_CONNECT` / `BLUETOOTH_SCAN`. `BLUETOOTH` is
  ///   declared `maxSdkVersion="30"`, so on 31+ the platform drops it from the
  ///   manifest and `permission_handler` reports it **denied with no dialog** —
  ///   asking for it (as this used to, first in the list) bricks mesh on every
  ///   modern Android device. Location is not needed either: `BLUETOOTH_SCAN`
  ///   is declared `neverForLocation`.
  /// - API ≤30: `BLUETOOTH` / `BLUETOOTH_ADMIN` are install-time permissions
  ///   and cannot be requested; a BLE scan there really does need location.
  ///
  /// iOS goes through CoreBluetooth instead — see [_ensureAdapterReady].
  Future<({String permission, bool permanent})?> _ensurePermissions() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    final sdk = await _androidSdk();
    final required = sdk >= 31
        ? const [ph.Permission.bluetoothConnect, ph.Permission.bluetoothScan]
        : const [ph.Permission.locationWhenInUse];
    for (final permission in required) {
      final status = await permission.request();
      Log.debug('meshtastic permission $permission → $status');
      if (!status.isGranted) {
        return (
          permission: permission.toString(),
          permanent: status.isPermanentlyDenied,
        );
      }
    }
    return null;
  }

  /// Waits for a usable Bluetooth adapter, or returns why it isn't.
  ///
  /// This is also **iOS's authorisation check**, on purpose. `permission_
  /// handler`'s iOS Bluetooth strategy reads `CBCentralManager.authorization`
  /// without ever triggering the system prompt, and maps `notDetermined` to
  /// *denied* — so asking it before any CoreBluetooth work (which is when a
  /// fresh install always is) reports a denial the user was never given the
  /// chance to grant. Instead we let CoreBluetooth itself answer: the adapter
  /// settles on `unauthorized` only after a real refusal, and the prompt is
  /// raised by the first scan/connect.
  Future<Failure?> _ensureAdapterReady() async {
    // The state settles asynchronously — CBCentralManager starts at `unknown`
    // and reports `on` only after init, so a bare `.first` reads too early and
    // falsely reports Bluetooth off.
    final BluetoothAdapterState state;
    try {
      state = await (_adapterStates ?? FlutterBluePlus.adapterState)
          .firstWhere((s) => s != BluetoothAdapterState.unknown)
          .timeout(_adapterTimeout);
    } on TimeoutException {
      Log.warning('meshtastic initialize: adapter state never settled');
      return const UnexpectedFailure(
        'Bluetooth is not responding — check it is enabled and allowed for '
        'this app, then try again',
      );
    }
    Log.debug('meshtastic initialize: adapter state = $state');
    return switch (state) {
      BluetoothAdapterState.on => null,
      // iOS-only state: the user refused the Bluetooth prompt. Telling them to
      // "turn Bluetooth on" would be wrong — it already is.
      BluetoothAdapterState.unauthorized => const PermissionDeniedFailure(
        'Bluetooth access is off for this app — enable it in system settings',
      ),
      _ => const UnexpectedFailure('Bluetooth is not enabled'),
    };
  }

  /// Android API level, cached. Falls back to 31 (the modern permission model)
  /// if the platform channel can't answer — the safer guess, because asking
  /// for `BLUETOOTH` on a modern device is unrecoverable while asking for
  /// CONNECT/SCAN on an old one merely prompts.
  Future<int> _androidSdk() async {
    if (_cachedSdk != null) return _cachedSdk!;
    try {
      final details = await DeviceInfoService.load();
      return _cachedSdk = details.sdkInt ?? 31;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'meshtastic android sdk');
      return _cachedSdk = 31;
    }
  }
}
