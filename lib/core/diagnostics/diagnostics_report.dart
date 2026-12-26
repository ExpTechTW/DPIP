/// The diagnostics half of a debug dump: what this build, this device and this
/// install currently are.
///
/// **Deliberately English-only.** The labels here are pasted into bug reports
/// and read by maintainers, so a fixed vocabulary is worth more than a
/// localized one — and the values beside them (`arm64`, `release`, an APNs
/// token) never translate anyway.
///
/// It sits in core rather than on the Developer page because two screens ask
/// for it now: the page that renders it row by row, and the More menu's one-tap
/// dump. A second copy would drift, and the copy that drifts is the one being
/// pasted into the bug report.
library;

import 'dart:io';

import 'package:dpip/core/build_info.g.dart';
import 'package:dpip/core/diagnostics/background_location_section.dart';
import 'package:dpip/core/diagnostics/diagnostics_section.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/geo/track/location_track.dart';
import 'package:dpip/core/network/cache/etag_cache_store.dart';
import 'package:dpip/core/network/network_usage_store.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/push/live_activity_registration.dart';
import 'package:dpip/core/platform/background/background_execution.dart';
import 'package:dpip/core/platform/background/background_location.dart';
import 'package:dpip/core/platform/background/unused_app_restrictions.dart';
import 'package:dpip/core/platform/device/device_info.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/storage/app_database.dart';
import 'package:dpip/core/storage/app_storage_scan.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Everything one [DiagnosticsCollector.collect] pass gathered.
///
/// The last four are raw readings the sections already summarise in words; the
/// Developer page draws its charts from them rather than scanning twice.
typedef DiagnosticsReport = ({
  List<DiagnosticsSection> sections,
  List<HourUsage>? usageHistory,
  List<HourUsage>? usageWeek,
  StorageScan storage,
  List<TableStat> tables,
});

/// Reads every subsystem that can explain a support question.
///
/// Takes its services rather than reaching for a locator, so a test can hand it
/// fakes and so the read happens where the caller decides — the page does it
/// once after its first frame, the More menu does it on the tap.
class DiagnosticsCollector {
  const DiagnosticsCollector({
    required this.notifications,
    required this.database,
    required this.backgroundLocation,
    this.etagCache,
    this.networkUsage,
    this.liveActivities,
    this.liveActivityRegistration,
  });

  final NotificationService notifications;
  final AppDatabase database;
  final BackgroundLocationService backgroundLocation;

  /// Null when the cache database could not be opened — the rows it feeds then
  /// read as dashes rather than zeroes.
  final EtagCacheStore? etagCache;
  final NetworkUsageStore? networkUsage;

  /// The Live Activity switch and push-to-start token, and the registration
  /// that reports them. Without them, or where the switch reads null (Android,
  /// iOS 17 and earlier), there is no Live Activity section.
  final LiveActivityAuthorization? liveActivities;
  final LiveActivityRegistration? liveActivityRegistration;

  /// One pass over every source. Sequential on purpose: these are cheap reads
  /// that each touch a different subsystem, and running them together only
  /// makes a slow one harder to find.
  Future<DiagnosticsReport> collect() async {
    final info = await PackageInfo.fromPlatform();
    final cacheStats = await etagCache?.stats();
    final usage = await networkUsage?.stats();
    final usageHistory = await networkUsage?.history();
    final usageWeek = await networkUsage?.history(
      hours: 24 * 7,
      bucketHours: 6,
    );
    final storage = await const StorageScanner().scan();
    final tables = await database.tableStats();
    final device = await DeviceInfoService.load();
    final bgLocation = await backgroundLocation.diagnostics();
    // Read-only, and absent on a device that has never recorded one — a fresh
    // install and a denied background grant both land here, and neither is an
    // error worth a row that says so.
    final track = await LocationTrack.open();
    final trackStats = await track?.stats();
    await track?.close();
    // The two states that silently end background reporting while every
    // permission above still reads "granted" — and the two that were missing
    // from the dump people paste when asking why they got no alert.
    final execution = await BackgroundExecutionService().status();
    final unusedApp = await UnusedAppRestrictionsService().status();
    // Track the build by the git commit it was built from (kGitCommit is kept
    // current by the .githooks generator — see tool/dev/setup.sh), falling
    // back to the platform build number outside a repo.
    final buildRef = kGitCommit == 'unknown' ? info.buildNumber : kGitCommit;
    // Show the platform's own push token: FCM on Android, APNs on iOS.
    //
    // Read back from settings rather than asked for again. It is the same value
    // the backend was registered with, which is the one worth seeing in a
    // report — a freshly queried token that differs from the stored one would
    // look reassuring and be exactly the bug.
    final fcmToken = Platform.isAndroid ? notifications.token : null;
    final apnsToken = Platform.isIOS ? notifications.token : null;
    final liveActivitiesOn = await liveActivities?.isEnabled();
    final liveActivityToken = liveActivitiesOn == null
        ? null
        : await liveActivities?.pushToStartToken();

    final rendererVersion = ReportPicture.nativeVersion().when(
      ok: (version) => version,
      err: (failure) => switch (failure) {
        ReportPictureFailure(
          reason: ReportPictureFailureReason.unsupportedAbi,
        ) =>
          'Incompatible',
        _ => 'Unavailable',
      },
    );

    final sections = <DiagnosticsSection>[
      _appSection(info, rendererVersion: rendererVersion, buildRef: buildRef),
      _platformSection(device),
      _deviceSection(device),
      _pushSection(fcmToken: fcmToken, apnsToken: apnsToken),
      if (liveActivitiesOn != null)
        _liveActivitySection(
          liveActivityRegistration,
          enabled: liveActivitiesOn,
          token: liveActivityToken,
        ),
      backgroundLocationSection(
        bgLocation,
        trackStats: trackStats,
        execution: execution,
        unusedApp: unusedApp,
      ),
      _etagCacheSection(cacheStats),
      _tablesSection(tables),
      _storageSection(storage),
      _networkUsageSection(usage),
    ];
    return (
      sections: sections,
      usageHistory: usageHistory,
      usageWeek: usageWeek,
      storage: storage,
      tables: tables,
    );
  }
}

DiagnosticsSection _appSection(
  PackageInfo info, {
  required String rendererVersion,
  required String buildRef,
}) => (
  title: 'App',
  fields: [
    // The build's own name — `26w33a`, `26.1` — which is the only
    // version a user is ever asked for and the only one that is unique
    // per build. It appears nowhere else: Apple is told the train
    // (`26.1.0`) because it rejects anything with a letter in it, so
    // every snapshot looks identical in TestFlight and in Settings →
    // General → About. This row is where a tester finds out which one
    // they actually have.
    (label: 'Version', value: AppBuild.label),
    (label: 'eq-report-pic', value: rendererVersion),
    // What the platform believes, kept beside it: it is what App Store
    // Connect and Play show, so a support conversation needs both.
    (label: 'Store version', value: '${info.version} (${info.buildNumber})'),
    (label: 'Build', value: buildRef),
    (label: 'Build mode', value: _buildMode),
  ],
);

DiagnosticsSection _platformSection(DeviceDetails device) => (
  title: 'Platform',
  fields: [
    (label: 'OS', value: _osName),
    (label: 'OS version', value: device.osVersion),
    if (device.sdkInt != null)
      (label: 'Android API level', value: '${device.sdkInt}'),
    (label: 'Locale', value: Platform.localeName),
  ],
);

DiagnosticsSection _deviceSection(DeviceDetails device) => (
  title: 'Device',
  fields: [
    (label: 'Manufacturer', value: device.manufacturer),
    (label: 'Model', value: device.model),
    (label: 'Identifier', value: device.identifier),
  ],
);

DiagnosticsSection _pushSection({
  required String? fcmToken,
  required String? apnsToken,
}) => (
  title: 'Push',
  fields: [
    if (Platform.isAndroid) (label: 'FCM token', value: fcmToken),
    if (Platform.isIOS) (label: 'APNs token', value: apnsToken),
  ],
);

/// iOS 18 and later. The token is what a test push-to-start is sent to,
/// and the report row says whether the backend has it.
DiagnosticsSection _liveActivitySection(
  LiveActivityRegistration? registration, {
  required bool enabled,
  required String? token,
}) => (
  title: 'Live Activity',
  fields: [
    (label: 'Live Activities', value: enabled ? 'on' : 'off'),
    (label: 'Live Activity token', value: token),
    (label: 'Live Activity report', value: _liveActivityReport(registration)),
  ],
);

/// The last Live Activity token report: this run's, with how it ended, or
/// failing that when the backend last answered in an earlier run.
String _liveActivityReport(LiveActivityRegistration? registration) {
  final now = AppTime.utc;
  final last = registration?.lastReport;
  if (last != null) {
    final outcome = switch (last.outcome) {
      LiveActivityReportOutcome.accepted => 'accepted (2xx)',
      LiveActivityReportOutcome.unregistered => 'not registered (401)',
      LiveActivityReportOutcome.rejected => 'rejected (${last.status})',
      LiveActivityReportOutcome.failed =>
        'failed (${last.status ?? 'no answer'})',
    };
    return '${diagnosticsAge(now.difference(last.at))} ago · $outcome';
  }
  final answered = registration?.lastAnsweredAt;
  if (answered == null) return 'never';
  return '${diagnosticsAge(now.difference(answered))} ago · answered (earlier run)';
}

DiagnosticsSection _etagCacheSection(EtagCacheStats? cacheStats) => (
  title: 'ETag cache',
  fields: [
    (label: 'Entries', value: cacheStats == null ? '—' : '${cacheStats.rows}'),
    (
      label: 'Size on disk',
      value: cacheStats == null ? '—' : formatBytes(cacheStats.bytes),
    ),
  ],
);

/// Which table is actually costing the space. "The database is 40 MB" is
/// not something anyone can act on; "mesh_node_metrics is 38 MB across
/// 900,000 rows" names both the table and the retention window that is
/// wrong.
DiagnosticsSection _tablesSection(List<TableStat> tables) => (
  title: 'SQLite tables',
  fields: [
    (label: 'Tables', value: '${tables.length} across two files'),
    (label: 'Rows', value: '${tables.fold(0, (sum, t) => sum + t.rows)}'),
    (
      label: 'Measured',
      value: tables.isEmpty
          ? '—'
          : tables.first.onDisk
          ? 'on-disk pages (dbstat)'
          // Says so explicitly: the payload sum excludes indexes and
          // page overhead, so it reads lower than the file itself and
          // the difference is not a leak.
          : 'payload only (no dbstat)',
    ),
  ],
);

/// What iOS Settings ("文件與資料") and Android Settings report, split
/// into the app's own categories. The SQLite body budget (350 MB) is not
/// the whole story — the DB file carries page overhead and the OS-level
/// caches are separate.
DiagnosticsSection _storageSection(StorageScan storage) => (
  title: 'Storage',
  fields: [
    (label: 'Total on disk', value: formatBytes(storage.totalBytes)),
    for (final slice in storageBreakdown(storage))
      (
        label: slice.label,
        value:
            '${formatBytes(slice.bytes)} '
            '(${(slice.bytes / storage.totalBytes * 100).toStringAsFixed(1)}%)',
      ),
    // Why the total is what it is: the biggest individual files. A
    // runaway in tmp (MapLibre's transient tile work, aborted native
    // writes) shows up here by name long before the pie chart explains
    // anything.
    if (storage.files.isNotEmpty) ...[
      (label: 'Largest files', value: null),
      for (final file in storage.files.take(8))
        (label: file.shortPath, value: formatBytes(file.bytes)),
    ],
  ],
);

/// Every figure here is the same pair of trailing windows, so they can be
/// read against each other.
DiagnosticsSection _networkUsageSection(NetworkUsage? usage) => (
  title: 'Network usage',
  fields: [
    (
      label: 'Downloaded · last 24h',
      value: usage == null ? '—' : formatBytes(usage.last24h),
    ),
    (
      label: 'Downloaded · last 7d',
      value: usage == null ? '—' : formatBytes(usage.last7d),
    ),
    (
      label: 'Traffic saved · last 24h',
      value: usage == null ? '—' : formatBytes(usage.saved24h),
    ),
    (
      label: 'Traffic saved · last 7d',
      value: usage == null ? '—' : formatBytes(usage.saved7d),
    ),
    (
      label: 'Hit rate · last 24h',
      value: usage == null
          ? '—'
          : _formatRate(usage.hitRate24h, usage.hits24h, usage.total24h),
    ),
    (
      label: 'Hit rate · last 7d',
      value: usage == null
          ? '—'
          : _formatRate(usage.hitRate7d, usage.hits7d, usage.total7d),
    ),
  ],
);

/// Formats a cache hit rate as `NN% (hits/total)`, or a dash when the window
/// saw no cacheable request at all — 0% would read as "the cache is failing".
String _formatRate(double rate, int hits, int total) =>
    total == 0 ? '—' : '${(rate * 100).toStringAsFixed(0)}% ($hits/$total)';

String get _osName => Platform.isIOS
    ? 'iOS'
    : Platform.isAndroid
    ? 'Android'
    : Platform.operatingSystem;

String get _buildMode {
  if (kReleaseMode) return 'release';
  if (kProfileMode) return 'profile';
  return 'debug';
}
