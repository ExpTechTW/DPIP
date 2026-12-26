/// What a report's id, origin time and location say, shared by the catalogue
/// row and the full report.
library;

/// Getters read off the fields a [PartialEarthquakeReport] and an
/// [EarthquakeReport] have in common.
mixin ReportIdentity {
  String get id;
  String get location;

  /// Origin time as Unix **milliseconds**.
  int get time;

  /// Leading CWA serial segment (e.g. `115032` or `115000`).
  String get serial => id.split('-').first;

  /// `…000` serials are 小區域有感 — no numbered CWA report.
  bool get isLocalFelt => serial.endsWith('000');

  /// Numbered CWA report id, or null when [isLocalFelt].
  String? get number => isLocalFelt ? null : serial;

  bool get hasNumber => number != null;

  /// Origin time in UTC.
  DateTime get originTimeUtc =>
      DateTime.fromMillisecondsSinceEpoch(time, isUtc: true);

  /// Short place string — prefer the parenthetical CWA locality when present.
  String get shortLocation {
    final open = location.indexOf('(');
    final close = location.indexOf(')');
    if (open >= 0 && close > open) {
      var inner = location.substring(open + 1, close);
      if (inner.startsWith('位於')) inner = inner.substring(2);
      return inner.trim();
    }
    final fang = location.indexOf('方');
    if (fang >= 0) return location.substring(0, fang + 1).trim();
    return location.trim();
  }
}
