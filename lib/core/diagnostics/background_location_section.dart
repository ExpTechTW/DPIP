/// The background-location part of a diagnostics dump: what the native side
/// says about its own spine, wakes, reports, watchdog and heartbeat.
library;

import 'package:dpip/core/diagnostics/diagnostics_section.dart';
import 'package:dpip/core/platform/background/background_execution.dart';
import 'package:dpip/core/platform/background/unused_app_restrictions.dart';
import 'package:dpip/core/storage/app_storage_scan.dart';

/// Whether the app is still being told where the device is while it is
/// closed — which is what decides whether a disaster alert reaches the
/// right township. Every value here comes from the platform rather than
/// from what Dart believes it asked for: the failure this exists to catch
/// is precisely the one where the app thinks it armed something and the OS
/// is delivering nothing. `Armed` is the answer that matters; the rest
/// says why it is what it is.
DiagnosticsSection backgroundLocationSection(
  Map<String, Object?> bgLocation, {
  required ({int fixes, int bytes, DateTime? oldest})? trackStats,
  required BackgroundExecutionStatus execution,
  required UnusedAppRestrictions unusedApp,
}) => (
  title: 'Background location',
  fields: [
    (label: 'Requested', value: _yesNo(bgLocation['enabled'])),
    (label: 'Authorization', value: bgLocation['authorization'] as String?),
    (label: 'Armed', value: _yesNo(bgLocation['armed'])),
    // Why nothing is armed, when that is the answer. Without it the rows
    // above read "Requested: yes / Armed: no" and stop, which is the
    // shape this bug arrived in: a state with no stated cause.
    if (bgLocation['blocked'] != null)
      (label: 'Blocked by', value: bgLocation['blocked'] as String?),
    (label: 'Spine', value: bgLocation['spine'] as String?),
    (label: 'Push token held', value: _yesNo(bgLocation['hasToken'])),
    // Wakes and reports are separate counts on purpose. "Woke 40 times,
    // reported never" and "never woke" are different faults with
    // different fixes, and a single last-report row cannot tell them
    // apart — it says `never` for both.
    (label: 'Wakes', value: _wakes(bgLocation)),
    // Fixes and bytes together: the ratio is the compression working or
    // not, and a count that climbs while the file does not (or the other
    // way round) is the first sign the delta chain has gone wrong.
    if (trackStats != null)
      (
        label: 'Track fixes',
        value: '${trackStats.fixes} · ${formatBytes(trackStats.bytes)}',
      ),
    if (bgLocation['lastGeofenceError'] != null)
      (
        label: 'Geofence error',
        value: bgLocation['lastGeofenceError'] as String?,
      ),
    if (bgLocation.containsKey('lastGeofenceTransitionAt'))
      (label: 'Last geofence exit', value: _lastGeofenceTransition(bgLocation)),
    (label: 'Last attempt', value: _lastAttempt(bgLocation)),
    (label: 'Last success', value: _lastSuccess(bgLocation)),
    if (bgLocation.containsKey('throttledCount'))
      (label: 'Throttle skips', value: _throttled(bgLocation)),
    if (bgLocation.containsKey('nextAlarmAt'))
      (label: 'Next alarm', value: _nextAlarm(bgLocation)),
    if (bgLocation.containsKey('watchdogState')) ...[
      (label: 'Watchdog', value: _watchdog(bgLocation)),
      (label: 'Watchdog runs', value: _watchdogRuns(bgLocation)),
      (label: 'Watchdog repair attempts', value: _watchdogRepairs(bgLocation)),
    ],
    if (bgLocation.containsKey('heartbeatState'))
      (label: 'Report heartbeat', value: _heartbeat(bgLocation)),
    (label: 'Centred on', value: _centre(bgLocation)),
    (label: 'Detail', value: bgLocation['detail'] as String?),
    (
      label: 'Background execution',
      value: !execution.known
          ? 'unknown'
          : execution.restricted
          ? (execution.lockedByPolicy ? 'blocked by policy' : 'RESTRICTED')
          : 'allowed',
    ),
    if (execution.standbyBucket != null)
      (label: 'Standby bucket', value: execution.standbyBucket),
    (label: 'Kept active', value: _keptActive(unusedApp)),
    if (execution.vendorManaged)
      (
        label: 'Vendor power manager',
        value: '${execution.manufacturer} — not detectable, check by hand',
      ),
  ],
);

/// A platform bool as text. Null (the platform did not answer, e.g. the channel
/// is absent) is a dash rather than "no": not knowing is not the same as off.
String _yesNo(Object? value) => switch (value) {
  true => 'yes',
  false => 'no',
  _ => '—',
};

/// The last report attempt as `<age> ago · ok (200)`, or why there is none.
///
/// The age matters more than the timestamp: "4 minutes ago" and "6 days ago"
/// are the difference between working and dead, and the failed case is worth
/// showing rather than hiding — a device that fires and gets a 500 needs a
/// different fix from one that never fires.
String _lastAttempt(Map<String, Object?> d) {
  final at = d['lastAttemptAt'] ?? d['lastReportAt'];
  if (at is! int) return 'never';
  final when = DateTime.fromMillisecondsSinceEpoch(at);
  // wall-clock: the native background task stamps this with the device
  // clock, so its age is measured by the same one. Likewise below.
  final age = DateTime.now().difference(when);
  final ok = (d['lastAttemptOk'] ?? d['lastReportOk']) == true;
  final code = d['lastAttemptCode'] ?? d['lastReportCode'];
  return '${diagnosticsAge(age)} ago · ${_outcome(ok, code)}';
}

/// Last confirmed 2xx result, kept apart from the most recent failed attempt.
String _lastSuccess(Map<String, Object?> d) {
  final fallback = d['lastReportOk'] == true ? d['lastReportAt'] : null;
  final at = d['lastSuccessAt'] ?? fallback;
  if (at is! int) return 'never';
  final code = d['lastSuccessCode'] ?? d['lastReportCode'];
  // wall-clock: a native-task stamp, in device time.
  return '${diagnosticsAge(DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(at)))} '
      'ago${code is int ? ' · $code' : ''}';
}

/// Throttle skips are expected control flow, not failed report attempts.
String _throttled(Map<String, Object?> d) {
  final count = d['throttledCount'];
  if (count is! int || count == 0) return 'none';
  final at = d['lastThrottledAt'];
  if (at is! int) return '$count';
  // wall-clock: a native-task stamp, in device time.
  final age = DateTime.now().difference(
    DateTime.fromMillisecondsSinceEpoch(at),
  );
  return '$count · last ${diagnosticsAge(age)} ago';
}

String _nextAlarm(Map<String, Object?> d) {
  final at = d['nextAlarmAt'];
  if (at is! int) return '—';
  final remaining = DateTime.fromMillisecondsSinceEpoch(at)
      // wall-clock: the OS alarm scheduler's own time, in device time.
      .difference(DateTime.now());
  if (remaining.isNegative) return 'due (OS may deliver it late)';
  return 'in ${diagnosticsAge(remaining)}';
}

String _relativeTime(Object? value, {required String absent}) {
  if (value is! int) return absent;
  final delta = DateTime.fromMillisecondsSinceEpoch(value)
      // wall-clock: every value passed here is a native stamp, device time.
      .difference(DateTime.now());
  return delta.isNegative
      ? '${diagnosticsAge(-delta)} ago'
      : 'in ${diagnosticsAge(delta)}';
}

String _watchdog(Map<String, Object?> d) {
  final state = d['watchdogState'] as String? ?? 'unknown';
  final health = switch (state) {
    'query unavailable' => 'health unknown',
    _ when d['watchdogScheduled'] != true => 'NOT SCHEDULED',
    _ when d['watchdogOverdue'] == true => 'OVERDUE',
    _ => 'healthy',
  };
  final next = _relativeTime(d['watchdogNextAt'], absent: 'next unknown');
  return '$state · $health · $next';
}

String _watchdogRuns(Map<String, Object?> d) {
  final count = d['watchdogRunCount'];
  final last = _relativeTime(d['watchdogLastRunAt'], absent: 'never');
  return '${count is int ? count : 0} · last $last';
}

String _watchdogRepairs(Map<String, Object?> d) {
  final count = d['watchdogRepairCount'];
  final last = _relativeTime(d['watchdogLastRepairAt'], absent: 'never');
  return '${count is int ? count : 0} · last $last';
}

/// The report heartbeat: its job, its last run and what that run did, and when
/// it next comes due — `nothing to resend` before any report has succeeded.
/// Its own row, because its lines in the native ring are the first to be
/// pushed out on a device whose alarm path is busy.
String _heartbeat(Map<String, Object?> d) {
  final state = d['heartbeatState'] as String? ?? 'unknown';
  final ran = d['heartbeatLastRunAt'] is int
      ? 'last run ${_relativeTime(d['heartbeatLastRunAt'], absent: '')}'
      : 'never run';
  final outcome = d['heartbeatLastOutcome'];
  final due = d['heartbeatDueAt'] is int
      ? 'due ${_relativeTime(d['heartbeatDueAt'], absent: '')}'
      : 'nothing to resend';
  return '$state · $ran${outcome is String ? ' ($outcome)' : ''} · $due';
}

String _lastGeofenceTransition(Map<String, Object?> d) {
  final at = d['lastGeofenceTransitionAt'];
  if (at is! int) return 'never';
  // wall-clock: a native-task stamp, in device time.
  final age = DateTime.now().difference(
    DateTime.fromMillisecondsSinceEpoch(at),
  );
  return '${diagnosticsAge(age)} ago';
}

/// A negative code is a reason the request was never made, not an HTTP status.
/// It has to read as one: `failed (-2)` sends whoever pastes it looking for a
/// network fault that never happened.
String _outcome(bool ok, Object? code) => switch (code) {
  -2 => 'no push token',
  -3 => 'no app version',
  // Not a failure: a report went out inside the last minute and this trigger
  // was dropped on purpose. Without a name it reads as an error code, and the
  // page exists so nobody has to guess what a number means.
  -4 => 'throttled (a report went out under a minute ago)',
  -1 => 'could not reach the server',
  final int c when c > 0 => ok ? 'ok ($c)' : 'failed ($c)',
  _ => ok ? 'ok' : 'failed',
};

/// How many times the OS woke the background path, by which spine woke it.
///
/// This is the row that separates the two failures a single `Last report:
/// never` collapses into: the OS never called us, or it called and every call
/// bailed out. They need opposite fixes.
String _wakes(Map<String, Object?> d) {
  final parts = <String>[
    for (final (label, key) in const [
      ('geofence', 'wakeGeofence'),
      ('alarm', 'wakeAlarm'),
      ('boot', 'wakeBoot'),
    ])
      if (d[key] case final int n when n > 0) '$label $n',
  ];
  return parts.isEmpty ? 'never woken' : parts.join(' · ');
}

/// Where the geofence / region sits, to 4 dp (~11 m — finer than either radius
/// and coarse enough not to be a precise home address in a pasted bug report).
String _centre(Map<String, Object?> d) {
  final lat = d['centreLat'];
  final lng = d['centreLng'];
  if (lat is! double || lng is! double) return '—';
  return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
}

/// Android's hibernation state in the dump's own vocabulary. `unavailable` is
/// reported as "n/a" rather than as a problem: a device too old for the API,
/// or without the Play services that back-port it, has nothing to change.
String _keptActive(UnusedAppRestrictions status) => switch (status) {
  UnusedAppRestrictions.exempt => 'yes',
  UnusedAppRestrictions.restricted => 'NO — will be hibernated',
  UnusedAppRestrictions.unavailable => 'n/a',
};
