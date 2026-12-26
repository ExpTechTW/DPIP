/// Reports the Live Activity push-to-start token to the notify backend.
///
/// The backend keeps it, with the system's Live Activities switch, for this
/// device's township; nothing starts a Live Activity from it yet. What it needs
/// is the current pairing of this device's push token, its push-to-start token
/// and that switch, so this sends the triple whenever any part of it changes,
/// and again after [LiveActivityRegistration.maxAge] so the backend can tell a
/// device that still reports from one that is gone.
///
/// Triggers: every state the platform reports after
/// [LiveActivityRegistration.start], plus whatever the services host passes to
/// [LiveActivityRegistration.ensure] (launch, resume, a changed push token, a
/// device-location report the backend accepted). An unchanged triple inside
/// `maxAge` costs nothing — no request is made.
library;

import 'dart:async';

import 'package:dpip/core/notifications/push/notify_report_registration.dart';
import 'package:dpip/core/platform/live_activity/live_activity_tokens.dart';
import 'package:dpip/core/settings/setting_keys.dart';

/// How a report ended: what the Developer page shows. The same outcomes every
/// per-device report has ([NotifyReportOutcome]).
typedef LiveActivityReportOutcome = NotifyReportOutcome;

/// One report: when it was made, how it ended, and the HTTP status when there
/// was one.
typedef LiveActivityReportResult = NotifyReportResult;

/// Sends one report; throws a `DioException` on a non-2xx answer.
typedef LiveActivityReport = Future<void> Function(
  String token,
  String pushToStartToken,
  bool enabled,
);

/// Keeps the backend's copy of the triple current, with the machinery every
/// per-device report shares ([NotifyReportRegistration]): pending until a 2xx
/// answers for the same triple, again after [maxAge], nothing before the
/// device is registered, behind the location report in the notify lane, one
/// pass at a time, and a failure retried with a doubling backoff.
class LiveActivityRegistration extends NotifyReportRegistration {
  LiveActivityRegistration({
    required super.settings,
    required super.token,
    required super.registered,
    required this._states,
    required this._report,
    super.now,
    super.maxAge,
    super.failedRetry,
    super.maxRetry,
  }) : super(
         reportedHash: SettingKeys.liveActivityReportedHash,
         reportedAtMs: SettingKeys.liveActivityReportedAtMs,
         name: 'live activity',
       );

  final Stream<LiveActivityState> _states;
  final LiveActivityReport _report;

  StreamSubscription<LiveActivityState>? _subscription;
  LiveActivityState? _state;

  /// Starts listening to the platform. Reports are made only after this — the
  /// services host calls it once onboarding is complete.
  @override
  void start() {
    _subscription ??= _states.listen((state) {
      _state = state;
      unawaited(ensure('live activity state'));
    });
  }

  @override
  bool get started => _subscription != null;

  @override
  Future<NotifyReport?> current() async {
    final state = _state;
    final pushToStart = state?.token;
    if (state == null || pushToStart == null) return null;
    return (
      identity: '$pushToStart\n${state.enabled}',
      send: (String token) => _report(token, pushToStart, state.enabled),
    );
  }

  @override
  void dispose() {
    super.dispose();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
