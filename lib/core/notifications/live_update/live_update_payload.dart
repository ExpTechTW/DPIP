/// The `lu` field of an FCM data push: one earthquake early warning report
/// for the Android Live Update, in the format notify-server-go's
/// `docs/LIVE_ACTIVITY_PAYLOAD.md` defines (§2, §5).
///
/// ```text
/// lu = <source t|c>|<event id>|<action u|e>|<ts>|<report>
/// TREM report (13 fields):
///   version|serial|flags|origin|lat|lng|epicentre|magnitude|depth|RK|max estimate|first-alert serial|local nsspe
/// CWA report (10 fields):
///   version|serial|flags|origin|lat|lng|epicentre|magnitude|depth|max estimate
/// ```
///
/// - `ts` is the sender's per-event timestamp, unix seconds, strictly
///   increasing within an event — the same value iOS receives as
///   `aps.timestamp`. The two sending sites throttle independently, so pushes
///   can arrive out of order, an update even after its event's end; the native
///   side drops any push whose `ts` is not above the last one it applied for
///   that event (`LiveUpdateStore`). A value below 10⁹ is not a unix time and
///   is refused, which is also what tells the format before `ts` apart: its
///   fourth field was the version, `1`.
/// - The push has no `title`, `body` or `content` — the keys every older app
///   version draws from — so an older version finds nothing to show and drops
///   it silently.
/// - Fields are `|`-separated in a fixed order; the sender turns a `|` in a
///   place name into the full-width `｜`, so splitting is safe.
/// - **An empty field is null.** For an intensity that means undetermined
///   (「—」), which is not the same as `0`, an estimate of "not felt" (「0級」).
/// - Field 1 is the version. An unknown version is not shown at all; fields
///   past the ones this version reads are ignored, and fields a shorter
///   string leaves out read as empty — the format only ever grows at the end.
/// - Intensities are the CWA 0–9 scale (5 = 5弱 … 9 = 7). The origin is unix
///   seconds; everything else the display needs is derived by the app.
///
/// Parsed by hand rather than generated: anything unreadable is null, never an
/// exception — a malformed Live Update must cost only itself, never the push
/// handler that also draws the ordinary alert. The shared vectors in
/// `test/fixtures/live_activity/payload_vectors.json` pin all of it.
library;

/// Who published the report. Each is its own notification, never merged.
enum LiveUpdateSource {
  /// 中央氣象署 — every user. `c` in the `lu` prefix.
  cwa('c'),

  /// ExpTech's TREM network — the users on its list. `t` in the prefix.
  trem('t');

  const LiveUpdateSource(this.code);

  /// The one-letter code the `lu` prefix carries.
  final String code;
}

/// What the push asks for.
enum LiveUpdateAction {
  /// `u`: create the Live Update, or update it in place.
  update('u'),

  /// `e`: show this last content, then remove it a few seconds later.
  end('e');

  const LiveUpdateAction(this.code);

  final String code;
}

/// One push's `lu` field: who, which event, what to do, and the report.
/// The one notification per source and event: `trem:<event id>`, as native
/// code keys its notification, its stored `ts` and its dismissal.
String liveUpdateKey(LiveUpdateSource source, String eventId) =>
    '${source.name}:$eventId';

final class LiveUpdatePush {
  const LiveUpdatePush({
    required this.source,
    required this.eventId,
    required this.action,
    required this.ts,
    required this.report,
  });

  /// The key in an FCM data map that carries this payload.
  static const String dataKey = 'lu';

  final LiveUpdateSource source;

  /// The publisher's event id — with [source], what one notification is.
  final String eventId;

  final LiveUpdateAction action;

  /// The sender's timestamp for this push, unix seconds; strictly increasing
  /// within an event, so it orders pushes that arrive out of order.
  final int ts;

  final LiveUpdateReport report;

  /// The smallest `ts` that is a unix time at all (2001-09-09).
  static const int minTs = 1000000000;

  /// Reads the `lu` field of an FCM data map; null when there is none or it
  /// cannot be used.
  static LiveUpdatePush? fromData(Map<String, dynamic> data) =>
      switch (data[dataKey]) {
        final String lu => parse(lu),
        _ => null,
      };

  /// Parses an `lu` value; null when its prefix, its `ts` or its report is
  /// unusable.
  static LiveUpdatePush? parse(String lu) {
    final fields = lu.split('|');
    if (fields.length < 5) return null;
    final source = switch (fields[0]) {
      't' => LiveUpdateSource.trem,
      'c' => LiveUpdateSource.cwa,
      _ => null,
    };
    final action = switch (fields[2]) {
      'u' => LiveUpdateAction.update,
      'e' => LiveUpdateAction.end,
      _ => null,
    };
    final eventId = fields[1];
    final ts = _digits.hasMatch(fields[3]) ? int.tryParse(fields[3]) : null;
    if (source == null ||
        action == null ||
        eventId.isEmpty ||
        ts == null ||
        ts < minTs) {
      return null;
    }
    final report = LiveUpdateReport.parse(source, fields.sublist(4));
    if (report == null) return null;
    return LiveUpdatePush(
      source: source,
      eventId: eventId,
      action: action,
      ts: ts,
      report: report,
    );
  }

  /// The prefix and report back as an `lu` value.
  String encode() =>
      '${source.code}|$eventId|${action.code}|$ts|${report.encode(source)}';
}

/// One report: the §2 string's fields, typed.
final class LiveUpdateReport {
  const LiveUpdateReport({
    required this.serial,
    required this.flags,
    required this.originTime,
    this.latitude,
    this.longitude,
    this.epicenter,
    this.magnitude,
    this.depthKm,
    this.rk,
    this.maxEstimate,
    this.firstAlertSerial,
    this.localNsspe = 0,
    this.sequence,
    this.concurrent,
  });

  /// The only version this app reads.
  static const int version = 1;

  final int serial;

  /// Bits: [alertFlag], [finalFlag], [cancelFlag], [nsspeFlag].
  final int flags;

  static const int alertFlag = 1;
  static const int finalFlag = 2;
  static const int cancelFlag = 4;

  /// TREM only: the report has an NSSPE (or OEEW) observation.
  static const int nsspeFlag = 8;

  final DateTime originTime;

  /// The epicentre; null on a cancel.
  final double? latitude;
  final double? longitude;
  final String? epicenter;
  final double? magnitude;
  final int? depthKm;

  /// TREM only: the first digit of RK, 1–4; null when there is none.
  final int? rk;

  /// The highest estimate anywhere, 0–9; null when undetermined.
  final int? maxEstimate;

  /// TREM only: the serial of the event's first alert report, once there is
  /// one.
  final int? firstAlertSerial;

  /// TREM only: the NSSPE level observed in the receiving device's own
  /// township, 0 when it is not in the list. Per township, like [sequence]
  /// and [concurrent].
  final int localNsspe;

  /// 序號: which of the earthquakes shown at once in the device's township,
  /// from the same source, this one is — 1 for the one that started first
  /// (§9.5). Null when absent or not a positive number.
  final int? sequence;

  /// 同時數: how many earthquakes from the same source are shown at once in
  /// the device's township, 1 or 2. Null when absent or not a positive
  /// number.
  final int? concurrent;

  bool get isAlert => flags & alertFlag != 0;
  bool get isFinal => flags & finalFlag != 0;
  bool get isCancelled => flags & cancelFlag != 0;
  bool get hasNsspe => flags & nsspeFlag != 0;

  /// The report's fields, after the `lu` prefix; null when the version is
  /// unknown or the serial, flags or origin time cannot be read.
  static LiveUpdateReport? parse(LiveUpdateSource source, List<String> fields) {
    String? at(int index) {
      if (index >= fields.length) return null;
      final value = fields[index];
      return value.isEmpty ? null : value;
    }

    if (at(0) != '$version') return null;
    final serial = _int(at(1));
    final flags = _int(at(2));
    final origin = _int(at(3));
    if (serial == null || flags == null || origin == null) return null;
    final trem = source == LiveUpdateSource.trem;
    final rk = trem ? _int(at(9)) : null;
    return LiveUpdateReport(
      serial: serial,
      flags: flags,
      originTime: DateTime.fromMillisecondsSinceEpoch(
        origin * 1000,
        isUtc: true,
      ),
      latitude: _double(at(4)),
      longitude: _double(at(5)),
      epicenter: at(6),
      magnitude: _double(at(7)),
      depthKm: _int(at(8)),
      rk: rk != null && rk >= 1 && rk <= 4 ? rk : null,
      maxEstimate: _level(at(trem ? 10 : 9)),
      firstAlertSerial: trem ? _int(at(11)) : null,
      localNsspe: trem ? _level(at(12)) ?? 0 : 0,
      sequence: _positive(at(trem ? 13 : 10)),
      concurrent: _positive(at(trem ? 14 : 11)),
    );
  }

  /// The §2 string for [source], every field in its place. 序號 and 同時數
  /// close the string, so a report without them ends before them.
  String encode(LiveUpdateSource source) {
    String text(Object? value) => value?.toString() ?? '';
    String decimal(double? value, int digits) =>
        value == null ? '' : value.toStringAsFixed(digits);
    return [
      '$version',
      '$serial',
      '$flags',
      '${originTime.millisecondsSinceEpoch ~/ 1000}',
      decimal(latitude, 2),
      decimal(longitude, 2),
      text(epicenter),
      decimal(magnitude, 1),
      text(depthKm),
      if (source == LiveUpdateSource.trem) ...[
        text(rk),
        text(maxEstimate),
        text(firstAlertSerial),
        '$localNsspe',
      ] else
        text(maxEstimate),
      if (sequence != null || concurrent != null) ...[
        text(sequence),
        text(concurrent),
      ],
    ].join('|');
  }
}

int? _int(String? value) => value == null ? null : int.tryParse(value);

/// Unix seconds as the sender writes them: decimal digits only, so neither a
/// sign nor `int.tryParse`'s `0x` form is read as a time.
final _digits = RegExp(r'^[0-9]+$');

double? _double(String? value) => value == null ? null : double.tryParse(value);

/// A count from 1; anything else reads as absent.
int? _positive(String? value) => switch (_int(value)) {
  final int count when count >= 1 => count,
  _ => null,
};

/// A 0–9 scale level; anything else reads as undetermined.
int? _level(String? value) => switch (_int(value)) {
  final int level when level >= 0 && level <= 9 => level,
  _ => null,
};
