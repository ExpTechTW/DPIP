/// The FCM entry point for the Android Live Update: a push's `lu` field, and
/// nothing else.
///
/// A Live Update push carries `lu` and no `title`, `body` or `content` — the
/// fields every older app version draws from — so an older version finds
/// nothing to show and drops it silently. This version reads it ahead of the
/// ordinary path (`app/push/push_entry.dart`), and a push without it never reaches
/// anything here.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_notifier.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/core/notifications/live_update/live_update_rules.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';

/// Draws the Live Update in a push's [data], if it carries one.
///
/// Null when [data] has no `lu` field: the push is not one, and the caller
/// handles it exactly as it always has. Otherwise what became of it — whether
/// or not anything was drawn, such a push has nothing else to show. Never
/// throws: this runs ahead of the ordinary alert's path.
///
/// [estimator] is the app's own estimate at the device (the earthquake
/// feature's); it is asked only when the report has something to estimate.
/// [notifier], [l10n], [now] and [clockOffset] default to the real ones and
/// exist for tests.
Future<LiveUpdateOutcome?> handleLiveUpdatePush(
  Map<String, dynamic> data, {
  required LiveUpdateLocalEstimator estimator,
  LiveUpdateNotifier? notifier,
  AppLocalizations? l10n,
  DateTime? now,
  Duration? clockOffset,
}) async {
  if (!data.containsKey(LiveUpdatePush.dataKey)) return null;
  try {
    final push = LiveUpdatePush.fromData(data);
    if (push == null) {
      Log.warning('live update: unreadable push, nothing drawn');
      return LiveUpdateOutcome.unreadable;
    }
    final local = needsLocalEstimate(push)
        ? await _estimate(estimator, push)
        : null;
    final at = now ?? AppTime.utc;
    final presentation = presentLiveUpdate(
      push,
      l10n ?? liveUpdateLocalizations(),
      now: at,
      local: local,
    );
    final LiveUpdateOutcome outcome;
    if (!presentation.expiresAt.isAfter(at)) {
      // A push for an earthquake past [liveUpdateMaxAge]: delivered so late it
      // is not about anything still going.
      outcome = LiveUpdateOutcome.expired;
    } else {
      outcome = await (notifier ?? LiveUpdateNotifier()).post(
        presentation,
        clockOffset: clockOffset ?? AppTime.calibratedTimeOffset,
      );
    }
    // `outdated` is a push whose ts was not after the last one applied for its
    // event — dropped, and logged here with the ts that lost.
    Log.info(
      'live update: ${presentation.key} ts ${push.ts} '
      '#${push.report.serial} ${push.action.code} → ${outcome.wire}',
    );
    return outcome;
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'live update');
    return LiveUpdateOutcome.failed;
  }
}

/// [estimator]'s answer for [push]; a failure costs only the estimate — the
/// report is still drawn, with its local intensity and countdown unknown.
Future<LiveUpdateLocalEstimate?> _estimate(
  LiveUpdateLocalEstimator estimator,
  LiveUpdatePush push,
) async {
  try {
    return await estimator.estimate(push);
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'live update: local estimate');
    return null;
  }
}

/// The language a Live Update is worded in: the device's, resolved the way
/// the app resolves it when no language is chosen in its settings.
///
/// Deliberately not the in-app choice. A push for a terminated app is drawn
/// on a background engine before any setting is loaded, and one event must
/// read the same whichever way its reports arrive — the home-screen Widget
/// follows the device language for the same reason.
///
/// Read through the binding, which every engine a push reaches has
/// initialised (awesome_notifications_fcm's background entry does it first).
AppLocalizations liveUpdateLocalizations([List<Locale>? deviceLocales]) =>
    lookupAppLocalizations(
      resolveAppLocale(
        deviceLocales ?? WidgetsBinding.instance.platformDispatcher.locales,
        appSupportedLocales,
      ),
    );
