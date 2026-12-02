/// Starts and stops native, autonomous background device-location reporting.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:flutter/services.dart';

/// Hands the platform everything it needs to POST `updateDeviceLocation` on its
/// own when the app is backgrounded or terminated — the Dart isolate isn't
/// running then, so the foreground [DeviceLocationReporter] can't. Native issues
/// the report autonomously, **event-driven** (only on real moves, so a parked
/// device costs nothing):
///   • iOS — **Significant Location Change** + a self-re-centering exit region +
///     visit monitoring (survives termination).
///   • Android — a low-power **EXIT geofence** via the Fused Location Provider,
///     monitored by Google Play services so it survives our process being killed
///     by an OEM battery manager; an independent 10–30 minute alarm repairs
///     silent geofence loss and covers devices without Play services. A durable
///     WorkManager watchdog repairs the alarm path only after it goes overdue.
/// Platform ([platform]: 1 iOS / 0 Android) and app [version] are fixed at
/// construction; only the push token varies per call.
///
/// Caveat the caller must respect: background delivery needs **"Always"
/// location** granted (gate [start] on it — the geofence/SLC can't prompt). On
/// iOS the in-app upgrade to Always also runs through this plugin — see
/// [requestAlways].
///
/// Best-effort: a platform failure is logged, never thrown, so it can't block
/// launch, and a missing channel (e.g. in tests / unsupported platform) is a
/// no-op.
class BackgroundLocationService {
  BackgroundLocationService({
    required this._platform,
    required this._version,
    MethodChannel? channel,
  }) : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel(
    'com.exptech.dpip/background_location',
  );

  final int _platform;
  final String _version;
  final MethodChannel _channel;

  /// **iOS only.** Asks Core Location to upgrade "While Using" to "Always" on
  /// the plugin's long-lived location manager, and answers with the
  /// authorization the user actually ends on: `always`, `whenInUse`,
  /// `denied`, `restricted` or `notDetermined`.
  ///
  /// The answer arrives only once the user has chosen — the native side waits
  /// for the system prompt to go away — or, when iOS will not show the prompt
  /// (it offers the upgrade once per install), after a short grace period with
  /// the unchanged status. Null when the channel is missing or failed.
  ///
  /// Static because the caller is `LocationService`, which has no reporting
  /// session to hang it off; the channel is the same one.
  static Future<String?> requestAlways([
    MethodChannel channel = _defaultChannel,
  ]) async {
    try {
      return await channel.invokeMethod<String>('requestAlways');
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location requestAlways');
      return null;
    }
  }

  /// Enables background reporting bound to the device push [token].
  Future<void> start(String token) async {
    try {
      await _channel.invokeMethod<void>('start', {
        'platform': _platform,
        'token': token,
        'version': _version,
      });
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location start');
    } on MissingPluginException {
      // Unsupported platform / test harness — nothing to start.
    }
  }

  /// A snapshot of whether background reporting is actually working, for the
  /// developer page. Empty where the channel isn't available.
  ///
  /// Both platforms answer with the same keys, so one UI renders both:
  /// `enabled` (the app asked for it), `authorization` (always / whenInUse /
  /// denied / restricted / notDetermined), `armed` (something is monitoring
  /// **now**), `spine` (which mechanism), `hasToken`, report-attempt/success
  /// timestamps and outcomes, `centreLat` / `centreLng` (where the fence or
  /// region sits) and a free-text `detail` line of platform specifics. Android
  /// additionally exposes throttle skips, the next alarm, and live WorkManager
  /// watchdog state.
  ///
  /// `armed` is the one that matters: every other value can look healthy on a
  /// device that is silently reporting nothing.
  Future<Map<String, Object?>> diagnostics() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'diagnostics',
      );
      return raw ?? const {};
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location diagnostics');
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// When the native side last saw a 2xx, in **device** time, or null when it
  /// never has or cannot say: the later of the background path's own success
  /// and the report record every path writes (`reportedAt`), which counts the
  /// report heartbeat too.
  Future<DateTime?> lastSuccessAt() async {
    final diagnostics = await this.diagnostics();
    int? latest;
    for (final key in const ['lastSuccessAt', 'reportedAt']) {
      final at = diagnostics[key];
      if (at is int && (latest == null || at > latest)) latest = at;
    }
    return latest == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(latest, isUtc: true);
  }

  /// When the background path itself last had a 2xx, in **device** time, or
  /// null when it never has or cannot say.
  ///
  /// Unlike [lastSuccessAt] it leaves out the report record every path
  /// writes: a foreground report recorded there, or a heartbeat resending the
  /// last reported point, put no newer position on the server than a fix
  /// still waiting to be reported — only the background path's own report of
  /// a fix it took does.
  Future<DateTime?> backgroundSuccessAt() async {
    final at = (await diagnostics())['lastSuccessAt'];
    return at is int
        ? DateTime.fromMillisecondsSinceEpoch(at, isUtc: true)
        : null;
  }

  // The report heartbeat's inputs. Native reports once when the device has had
  // no successful report for about three days, in every mode, and never asks
  // for a fix to do it — so everything it sends is handed over from here:
  //
  //   setReportIdentity {platform: int, version: String, token: String}
  //   setManualPoint    {lat: double, lng: double}
  //   clearManualPoint  (no arguments)
  //   recordReport      {lat: double, lng: double}
  //
  // None of them enables background reporting, and `stop` clears none of
  // them. A platform that has no heartbeat yet answers "not implemented",
  // which each call below takes as a quiet no-op: each answers false then.

  /// Hands native the push [token] a report is sent with, beside this
  /// service's platform and version. Call whenever the token changes, in every
  /// mode — a device that never [start]s still has to be reported as.
  Future<bool> setReportIdentity(String token) => _heartbeat(
    'setReportIdentity',
    {'platform': _platform, 'token': token, 'version': _version},
  );

  /// The point reported while a township is pinned by hand.
  Future<bool> setManualPoint({required double lat, required double lng}) =>
      _heartbeat('setManualPoint', {'lat': lat, 'lng': lng});

  /// Back to automatic: the heartbeat resends the last reported point.
  Future<bool> clearManualPoint() => _heartbeat('clearManualPoint');

  /// Tells native a report from this isolate was answered with a 2xx, and
  /// from where. Native stamps it with its own clock.
  Future<bool> recordReport({required double lat, required double lng}) =>
      _heartbeat('recordReport', {'lat': lat, 'lng': lng});

  Future<bool> _heartbeat(String method, [Map<String, Object?>? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location $method');
      return false;
    }
  }

  /// Writes everything the native background path recorded into the app's own
  /// log, and clears it.
  ///
  /// A background wake runs in a `BroadcastReceiver` (Android) with no Flutter
  /// isolate, so nothing it does can reach [Log] as it happens — and
  /// `android.util.Log` is logcat, which nobody can read from their own phone.
  /// The Android background path was invisible in the one diagnostic a user is
  /// able to send. Called once at bootstrap, so each line is reported once.
  Future<void> drainBreadcrumbs() async {
    try {
      final lines =
          await _channel.invokeListMethod<String>('drainBreadcrumbs') ??
          const <String>[];
      for (final line in lines) {
        final tab = line.indexOf('\t');
        if (tab < 0) {
          Log.info('background location (native): $line');
          continue;
        }
        final at = int.tryParse(line.substring(0, tab));
        final when = at == null
            ? ''
            : ' at ${DateTime.fromMillisecondsSinceEpoch(at).toIso8601String()}';
        Log.info(
          'background location (native)$when: ${line.substring(tab + 1)}',
        );
      }
    } on MissingPluginException {
      // Unsupported platform / test harness — nothing to drain.
    } on Object catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location breadcrumbs');
    }
  }

  /// Runs the native report path now, with whatever fix the OS last had.
  ///
  /// Exists so the background path can be exercised without waiting for a
  /// geofence crossing — the wait that made every previous attempt at this bug
  /// untestable.
  Future<void> reportNow() async {
    try {
      await _channel.invokeMethod<void>('reportNow');
    } on Object catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location reportNow');
    }
  }

  /// Deletes the on-device movement history.
  ///
  /// Native, not a file delete from here. The recorder caches its database
  /// handle for the life of the process, so a file removed from Dart would be
  /// an unlinked inode the native side keeps writing into — the rows come back
  /// on the next read and the space is never returned. The side that owns
  /// every write owns the delete too.
  Future<void> clearTrack() async {
    try {
      await _channel.invokeMethod<void>('clearTrack');
    } on MissingPluginException {
      // Unsupported platform / test harness — nothing recorded, nothing to
      // clear.
    } on Object catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location clearTrack');
    }
  }

  /// Merges a binary batch of packed `(t, latE4, lngE4)` little-endian `int64`
  /// triples into the native track database on its own writer queue.
  ///
  /// Returns `(added, total)` once committed, or null on failure / unsupported
  /// platform.
  Future<({int added, int total})?> mergeTrack(String batchFilePath) async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'mergeTrack',
        {'path': batchFilePath},
      );
      if (raw == null) return null;
      final added = (raw['added'] as num?)?.toInt();
      final total = (raw['total'] as num?)?.toInt();
      if (added == null || total == null) return null;
      return (added: added, total: total);
    } on MissingPluginException {
      return null;
    } on Object catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location mergeTrack');
      return null;
    }
  }

  /// Opens the platform document picker for importing a `.csv.gz` (or `.csv`)
  /// track file and returns a readable local file path, or null if cancelled.
  Future<String?> pickTrackFile() async {
    try {
      return await _channel.invokeMethod<String>('pickTrackFile');
    } on MissingPluginException {
      return null;
    } on Object catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location pickTrackFile');
      return null;
    }
  }

  /// Disables background reporting.
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'background location stop');
    } on MissingPluginException {
      // No-op where unavailable.
    }
  }
}
