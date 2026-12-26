/// Reads App API v2 event objects field by field: what a value has to look
/// like, which fields a card cannot do without, and what is logged when one is
/// dropped or ignored.
library;

import 'package:dpip/core/logging/log.dart';

/// The `expires` value, 9999-12-31T23:59:59Z in epoch milliseconds, that
/// marks a card whose end time is not known yet — a tsunami warning until it
/// is lifted.
const int kEventExpiresOpenMs = 253402300799000;

/// The `lang` and `cards` of a list or detail body.
(String, List<Object?>) readEventEnvelope(Object? json, String what) {
  final object = eventObject(json);
  if (object == null) {
    throw FormatException('App API v2 $what: the body is not a JSON object');
  }
  final lang = object['lang'];
  if (lang is! String) {
    throw FormatException(
      'App API v2 $what: "lang" is missing or not a string',
    );
  }
  final cards = object['cards'];
  if (cards is! List<Object?>) {
    throw FormatException('App API v2 $what: "cards" is missing or not a list');
  }
  return (lang, cards);
}

/// Reads one card or report with [read], logging what was dropped or ignored.
T? parseEventObject<T>(
  Object? json,
  String what,
  T Function(EventFieldReader) read, {
  String? requestedLang,
}) {
  final object = eventObject(json);
  if (object == null) {
    Log.warning('events v2: dropped a $what that is not a JSON object');
    return null;
  }
  final reader = EventFieldReader(object, requestedLang);
  try {
    final value = read(reader);
    if (reader.ignored.isNotEmpty) {
      Log.warning(
        'events v2: $what ${object['id']} — ignored malformed '
        '${reader.ignored.join(', ')}',
      );
    }
    return value;
  } on _MissingField catch (missing) {
    Log.warning(
      'events v2: dropped $what ${object['id']} — "${missing.field}" is '
      'missing or malformed',
    );
    return null;
  }
}

/// A required field that is absent or of the wrong shape. Thrown and caught
/// within [parseEventObject] only.
final class _MissingField implements Exception {
  const _MissingField(this.field);

  final String field;
}

/// Field access over one card or report object.
///
/// A required field throws [_MissingField] when absent or of the wrong shape.
/// An optional one reads as null when absent, and also when of the wrong
/// shape, in which case its name is added to [ignored].
final class EventFieldReader {
  EventFieldReader(this._json, this.requestedLang);

  /// The language the body was asked for; null when parsed on its own.
  final String? requestedLang;

  final Map<String, dynamic> _json;

  /// Optional fields that were present but of the wrong shape.
  final List<String> ignored = [];

  /// A JSON number, or a decimal string such as `"1001"`.
  int id() => eventCardId(_json['id']) ?? (throw const _MissingField('id'));

  int integer(String key) => eventInt(_json[key]) ?? (throw _MissingField(key));

  String string(String key) =>
      eventString(_json[key]) ?? (throw _MissingField(key));

  DateTime time(String key) =>
      eventInstant(integer(key)) ?? (throw _MissingField(key));

  T? optional<T>(String key, T? Function(Object?) parse) {
    final raw = _json[key];
    if (raw == null) return null;
    final value = parse(raw);
    if (value == null) ignored.add(key);
    return value;
  }

  late final String hazardCode = optional('hazard', eventString) ?? '';

  /// The end time, and whether it is the open-ended marker.
  late final EventExpiry expiry =
      optional('expires', eventExpiry) ?? (at: null, open: false);

  /// The township codes, keeping only the elements that are integers.
  List<int> area() {
    final raw = _json['area'];
    if (raw == null) return const [];
    if (raw is! List<Object?>) {
      ignored.add('area');
      return const [];
    }
    final codes = [for (final element in raw) ?eventInt(element)];
    if (codes.length != raw.length) ignored.add('area');
    return List.unmodifiable(codes);
  }
}

/// An end time: when, or that it is not known yet.
typedef EventExpiry = ({DateTime? at, bool open});

/// Both intact cards and damaged rows need the same deadline. Only numeric
/// wire values carry sentinel meanings. Null here means an invalid field.
EventExpiry? eventExpiry(Object? value) {
  if (value is String) {
    final at = _fixedOffsetExpiry(value);
    return at == null ? null : (at: at, open: false);
  }
  final ms = eventInt(value);
  if (ms == null) return null;
  if (ms == 0) return (at: null, open: false);
  if (ms == kEventExpiresOpenMs) return (at: null, open: true);
  final at = eventInstant(ms);
  return at == null ? null : (at: at, open: false);
}

final _expiryPattern = RegExp(
  r'^([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2}) UTC\+8$',
);

DateTime? _fixedOffsetExpiry(String value) {
  final match = _expiryPattern.firstMatch(value);
  if (match == null) return null;
  int field(int index) => int.parse(match[index]!);
  final year = field(1);
  final month = field(2);
  final day = field(3);
  final hour = field(4);
  final minute = field(5);
  final second = field(6);
  // DateTime normalizes overflow (e.g. February 30). Check every component
  // before shifting the Taipei wall clock, without entering the device zone.
  final wall = DateTime.utc(year, month, day, hour, minute, second);
  if (year == 0 ||
      wall.year != year ||
      wall.month != month ||
      wall.day != day ||
      wall.hour != hour ||
      wall.minute != minute ||
      wall.second != second) {
    return null;
  }
  return wall.subtract(const Duration(hours: 8));
}

final RegExp _decimal = RegExp(r'^-?[0-9]+$');

/// [value] as a card id: a JSON number, or a decimal string.
int? eventCardId(Object? value) => switch (value) {
  final String text when _decimal.hasMatch(text) => int.tryParse(text),
  _ => eventInt(value),
};

/// The widest instant [DateTime] can hold, in epoch milliseconds.
const int _maxEpochMs = 8640000000000000;

/// The largest integer a double holds exactly, 2^53.
const double _maxExactDouble = 9007199254740992;

/// [value] as an int: an int, or a double holding a whole number exactly.
int? eventInt(Object? value) => switch (value) {
  final int whole => whole,
  final double number
      when number.abs() <= _maxExactDouble &&
          number == number.truncateToDouble() =>
    number.toInt(),
  _ => null,
};

/// [value] as a string; null for anything else.
String? eventString(Object? value) => value is String ? value : null;

/// [value] as a bool; null for anything else.
bool? eventBool(Object? value) => value is bool ? value : null;

/// [value] as a JSON object, the same instance when it already is one.
Map<String, dynamic>? eventObject(Object? value) => switch (value) {
  final Map<String, dynamic> object => object,
  final Map<Object?, Object?> map when map.keys.every((key) => key is String) =>
    Map<String, dynamic>.from(map),
  _ => null,
};

/// The UTC instant [ms] epoch milliseconds in; null when [DateTime] cannot
/// hold it.
DateTime? eventInstant(int ms) => ms < -_maxEpochMs || ms > _maxEpochMs
    ? null
    : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
