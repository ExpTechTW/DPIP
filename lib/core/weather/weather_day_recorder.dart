/// Files the user's own weather into the durable day table, once per
/// observation.
///
/// The Home screen already asks the weather server for the township the user
/// selected; this is the one place that keeps any of the answers. It takes
/// primitives rather than a `WeatherRealtime` so `core/` does not import a
/// feature — the caller (Home) is allowed to know both, `core/` is not.
///
/// **Never `DateTime.now()`**: the day a reading belongs to is the day the
/// *server* observed it, on the Taipei calendar, so a device with a wrong clock
/// (or a reading that arrived an hour late from a background refresh) cannot
/// file itself under the wrong day.
library;

import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/storage/weather_day_store.dart';

/// Records the nearest station's observation against the user's township.
class WeatherDayRecorder {
  WeatherDayRecorder(this._store, {DateTime Function()? now})
    : _now = now ?? _calibratedNow;

  final WeatherDayStore _store;
  final DateTime Function() _now;

  /// Readings older than this are not filed: the Home card can resolve a
  /// stale station answer (a cached response, a resumed app), and attributing
  /// an hours-old temperature to today would be inventing a day's high.
  static const Duration maxAge = Duration(hours: 3);

  // A reading is filed against the calibrated clock, the same one every other
  // server timestamp in the app is aged by. No wall clock is involved.
  static DateTime _calibratedNow() => AppTime.utc;

  /// Files [temperature] and [rain1h] as observed at [time] (Unix seconds).
  ///
  /// [townCode] is the township the reading stands for. A reading with no
  /// township is not filed at all: the row's whole meaning is "the weather
  /// where the user was", and an unattributed row cannot answer the card's
  /// question.
  Future<void> record(
    String townCode, {
    required int time,
    double? temperature,
    double? rain1h,
  }) async {
    if (townCode.isEmpty) return;
    if (temperature == null && rain1h == null) return;

    final observed = DateTime.fromMillisecondsSinceEpoch(
      time * 1000,
      isUtc: true,
    );
    // Freshness is measured on the server's own clock; a stamp in the future is
    // a clock disagreement, not a reading, and is filed rather than trusted —
    // it is the day it claims to be that matters, not the age.
    if (_now().difference(observed) > maxAge) return;

    await _store.record(
      _taipeiDay(observed),
      town: townCode,
      temperature: temperature,
      rain1h: rain1h,
    );
  }

  /// `YYYY-MM-DD` for the Taipei day [instant] falls in.
  static String _taipeiDay(DateTime instant) {
    final taipei = AppTime.taipei(instant);
    return '${taipei.year.toString().padLeft(4, '0')}-'
        '${taipei.month.toString().padLeft(2, '0')}-'
        '${taipei.day.toString().padLeft(2, '0')}';
  }
}
