/// The machinery that keeps one per-device report on the notify backend
/// current — shared by the iOS Live Activity report
/// (`LiveActivityRegistration`) and the Android Live Update report
/// (`LiveUpdateRegistration`), which differ only in what they report.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart' show mustCallSuper, protected;

/// How a report ended: what the Developer page shows.
enum NotifyReportOutcome {
  /// A 2xx.
  accepted,

  /// 401: the backend has no record of this push token yet.
  unregistered,

  /// Another 4xx, other than 408 and 429: refused, not to be sent again.
  rejected,

  /// No answer, a 5xx, 408 or 429: retried.
  failed,
}

/// One report: when it was made, how it ended, and the HTTP status when there
/// was one.
typedef NotifyReportResult = ({
  DateTime at,
  NotifyReportOutcome outcome,
  int? status,
});

/// One report as it stands: the parts that identify it besides the push
/// token (hashed with it, never stored), and how to send it for a push
/// token — throwing a [DioException] on a non-2xx answer.
typedef NotifyReport = ({
  String identity,
  Future<void> Function(String token) send,
});

/// Keeps the backend's copy of one report current.
///
/// **Pending** is the persisted state, not a flag: the report differs from
/// the last one a 2xx answered for ([reportedHash]), or that answer is older
/// than [maxAge] ([reportedAtMs]). Only a 2xx writes them, so only a 2xx
/// clears it, and a failure leaves it pending for the next trigger — and for a
/// retry after [failedRetry]: doubling with each failure in a row up to
/// [maxRetry], or just once with [retryOnce]. A 4xx other than 401, 408 and
/// 429 is written as answered too: the backend asks for the same report not
/// to be sent again, and a change of any part sends it anyway.
///
/// **Not before the device is registered.** The backend answers 401 for a push
/// token no location report has registered, so nothing is sent until
/// `registered` says one has — and the report that registers it triggers
/// [ensure] again.
///
/// **Behind the location report.** Subclasses send through the notify lane at
/// `NotifyRequestPriority.deferred`: after any location report or
/// registration waiting there, and after any registration check still
/// preparing one. The backend limits them per address together, and the
/// location report is the one that decides where alerts go.
///
/// **One pass at a time.** Every trigger, the retry timer included, goes
/// through [ensure], which runs a single pass and folds whatever arrives
/// during it into one more — so a request is never sent twice for the same
/// state.
abstract class NotifyReportRegistration {
  NotifyReportRegistration({
    required this._settings,
    required this._token,
    required this._registered,
    required this.reportedHash,
    required this.reportedAtMs,
    required this.name,
    DateTime Function()? now,
    this.maxAge = const Duration(hours: 6),
    this.failedRetry = const Duration(minutes: 5),
    this.maxRetry = const Duration(hours: 1),
    this.retryOnce = false,
  }) : _now = now ?? (() => AppTime.utc);

  final SettingsStore _settings;

  /// This device's push token — the one device-location reports carry.
  final String? Function() _token;

  /// Whether a location report has registered that push token.
  final bool Function() _registered;
  final DateTime Function() _now;

  /// Where the hash of the last answered report is kept.
  final SettingKey<String> reportedHash;

  /// Where the time of that answer is kept (calibrated UTC millis).
  final SettingKey<int> reportedAtMs;

  /// What the log calls this report.
  final String name;

  /// How long an unchanged report stays good. Matches the backend, which
  /// refreshes an unchanged row at most this often.
  final Duration maxAge;

  /// The wait before retrying after a failure worth retrying (no answer, 5xx,
  /// 408, 429) — the backend's own advice for a 429.
  final Duration failedRetry;

  /// The longest the doubling may stretch [failedRetry] to.
  final Duration maxRetry;

  /// Retry a failure once after [failedRetry] rather than with a doubling
  /// backoff; after that it waits for the next trigger.
  final bool retryOnce;

  NotifyReportResult? _lastReport;

  /// The last report this run made, or null before the first. Not stored: a
  /// report from an earlier run is only known by [lastAnsweredAt].
  NotifyReportResult? get lastReport => _lastReport;

  /// When the backend last answered for good — a 2xx, or a refusal not to be
  /// sent again — in this run or an earlier one.
  DateTime? get lastAnsweredAt {
    final at = _settings.getInt(reportedAtMs);
    return at == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
  }

  Future<void>? _running;
  String? _again;
  Timer? _retry;
  int _failures = 0;

  static const String _retryReason = 'retry';

  /// Whether reporting has started; nothing is reported before.
  @protected
  bool get started;

  /// The report as it stands now, or null when there is nothing to report
  /// yet.
  @protected
  Future<NotifyReport?> current();

  /// Reports now if the current report is pending.
  ///
  /// Calls that arrive while one is running are folded into one more pass
  /// after it, so a state that changes mid-request is never left unreported
  /// and never reported twice.
  Future<void> ensure(String reason) {
    final running = _running;
    if (running != null) {
      _again = reason;
      return running;
    }
    return _running = _drain(reason).whenComplete(() => _running = null);
  }

  Future<void> _drain(String reason) async {
    String? next = reason;
    while (next != null) {
      _again = null;
      await _ensure(next);
      next = _again;
    }
  }

  Future<void> _ensure(String reason) async {
    try {
      if (!started) return;
      // This pass decides afresh; a retry scheduled before it is superseded.
      _retry?.cancel();
      _retry = null;
      final report = await current();
      final token = _token();
      if (report == null || token == null) return;

      final fingerprint = _hash('$token\n${report.identity}');
      final now = _now().toUtc();
      if (_fresh(fingerprint, now)) return;
      if (!_registered()) {
        Log.info('$name: waiting for the device to register ($reason)');
        return;
      }

      try {
        await report.send(token);
        _lastReport = (
          at: now,
          outcome: NotifyReportOutcome.accepted,
          status: null,
        );
        await _remember(fingerprint, now);
        _failures = 0;
        Log.info('$name: reported ($reason)');
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        _lastReport = (at: now, outcome: _outcome(status), status: status);
        if (status == 401) {
          // Registered here, unknown there: the next report the backend
          // accepts triggers another pass.
          _failures = 0;
          Log.info('$name: backend has no record of the device yet');
          return;
        }
        if (status != null &&
            status >= 400 &&
            status < 500 &&
            status != 408 &&
            status != 429) {
          // The same request would be refused again; remembered so it is not
          // re-sent on every resume. A change of any part sends it again.
          _failures = 0;
          await _remember(fingerprint, now);
          Log.warning('$name: rejected with $status ($reason)');
          return;
        }
        _failures++;
        if (retryOnce && reason == _retryReason) {
          Log.info('$name: failed again on retry, pending until next trigger');
          return;
        }
        final wait = _backoff();
        Log.info(
          '$name: failed ($reason), still pending — retrying in '
          '${wait.inSeconds}s',
        );
        _retry = Timer(wait, () {
          _retry = null;
          unawaited(ensure(_retryReason));
        });
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, '$name registration');
    }
  }

  static NotifyReportOutcome _outcome(int? status) {
    if (status == 401) return NotifyReportOutcome.unregistered;
    if (status != null &&
        status >= 400 &&
        status < 500 &&
        status != 408 &&
        status != 429) {
      return NotifyReportOutcome.rejected;
    }
    return NotifyReportOutcome.failed;
  }

  Duration _backoff() {
    if (retryOnce) return failedRetry;
    final wait = failedRetry * math.pow(2, math.min(_failures - 1, 16)).toInt();
    return wait > maxRetry ? maxRetry : wait;
  }

  bool _fresh(String fingerprint, DateTime now) {
    if (_settings.getString(reportedHash) != fingerprint) return false;
    final at = _settings.getInt(reportedAtMs);
    if (at == null) return false;
    final age = now.difference(
      DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
    );
    // A stamp from the future is a clock that moved, not a recent report.
    return !age.isNegative && age < maxAge;
  }

  Future<void> _remember(String fingerprint, DateTime now) async {
    await _settings.setString(reportedHash, fingerprint);
    await _settings.setInt(reportedAtMs, now.millisecondsSinceEpoch);
  }

  /// No token is stored, only a hash of the reported parts.
  static String _hash(String value) =>
      sha256.convert(utf8.encode(value)).toString();

  /// Starts reporting. The services host calls it once onboarding is
  /// complete.
  void start();

  @mustCallSuper
  void dispose() {
    _retry?.cancel();
    _retry = null;
  }
}
