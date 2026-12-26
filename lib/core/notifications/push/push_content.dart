/// Turning a push's payload into the notification it asks for, and its id into
/// one awesome accepts.
library;

import 'dart:convert';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:dpip/core/notifications/channels/alert_category.dart';

/// Fallback channel for a message with no/unknown `channel` — must be a
/// registered channel or the OS rejects the notification.
const String _fallbackChannelKey = 'announcement-general-v2';

/// Builds notification content from a message's `data` (preferred, legacy
/// format) falling back to its `notification` block, or null when there's
/// nothing to show.
///
/// Two payload shapes arrive here:
///
/// - **Flat** — `data['channel']` / `data['title']` / `data['body']` /
///   `data['id']`, the contract [ARCHITECTURE.md] describes.
/// - **Nested** — everything packed into `data['content']` as one JSON string
///   (`{channelKey, id, body, …}`), which is what the push producer still
///   sends: the FCM `notification` block carries the visible text while the
///   structured fields ride inside that string. Without reading it back,
///   every such message loses its channel and collapses onto the announcement
///   fallback — wrong sound, wrong tap routing.
///
/// Flat keys win where both exist. Nested JSON is parsed leniently: malformed
/// or non-object content is treated as absent, never thrown on.
/// [fallbackTitle] / [fallbackBody] stand in for an FCM `notification` block.
/// A silent-data push carries none, so its text has to come from the payload.
NotificationContent? contentFromData(
  Map<String, dynamic> data, {
  String? fallbackTitle,
  String? fallbackBody,
  bool? android,
}) {
  final nested = _nestedContent(data);
  String? nestedField(String name) => switch (nested?[name]) {
    final String value => value,
    final int value => value.toString(),
    _ => null,
  };
  final title =
      (data['title'] as String?) ?? fallbackTitle ?? nestedField('title');
  final body = (data['body'] as String?) ?? fallbackBody ?? nestedField('body');
  if (title == null && body == null) return null;
  final channelKey =
      (data['channel'] as String?) ??
      nestedField('channelKey') ??
      _fallbackChannelKey;
  final id = _resolveNotificationId(
    flat: data['id'],
    nested: nested?['id'],
    channelKey: channelKey,
    title: title,
    body: body,
  );
  final idText = (data['id'] as String?) ?? nestedField('id');
  return NotificationContent(
    id: id,
    channelKey: channelKey,
    title: title,
    body: body,
    // Carry channel + id on the payload so an awesome-displayed tap deep-links
    // symmetrically with the FCM-delivered path.
    payload: {'channel': channelKey, 'id': idText},
    wakeUpScreen: true,
    // `Alarm` on an alarm-volume channel only, which Android 16+ requires to
    // play it there ([alertCategoryFor]). Never on every push: awesome turns
    // `Alarm` into FLAG_INSISTENT | FLAG_NO_CLEAR — the sound repeats until
    // the notification is opened, reported as "the alert loops forever" —
    // which the build now removes (`AwesomeAlarmFlagsPatch`), but a category
    // still says what the alert is, and only an alarm-volume one is an alarm.
    category: alertCategoryFor(channelKey, android: android),
  );
}

/// The structured fields of a message whose producer nested them inside
/// `data['content']` as one JSON string — see [contentFromData]'s doc.
Map<String, dynamic>? _nestedContent(Map<String, dynamic> data) {
  final raw = data['content'];
  if (raw is! String || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// [data] as `createNotificationFromJsonData` should receive it: the same
/// payload, with `content.id` replaced by one awesome will accept.
///
/// The terminated-app path hands the producer's payload to awesome whole, and
/// awesome's own `createNotification` throws on an id outside the signed
/// 32-bit range — which `createNotificationFromJsonData` catches and turns into
/// a bare `false`. The producer's id is 40 bits wide, so on that path an
/// oversized id was not a collision but a push that never appeared. A missing
/// id fails the same way (awesome requires one), and gets the same derived id
/// [contentFromData] gives it.
///
/// `content` comes back as a decoded map, which awesome accepts as readily as
/// the JSON string. Anything without a usable `content` object is returned
/// untouched: there is no id to fix, and awesome rejects it either way.
Map<String, dynamic> jsonDataWithNotificationId(Map<String, dynamic> data) {
  final content = switch (data['content']) {
    final Map<dynamic, dynamic> map => Map<String, dynamic>.from(map),
    _ => _nestedContent(data),
  };
  if (content == null) return data;
  String? text(Object? value) => switch (value) {
    final String s => s,
    final int i => i.toString(),
    _ => null,
  };
  content['id'] = _resolveNotificationId(
    flat: data['id'],
    nested: content['id'],
    channelKey: text(content['channelKey']) ?? text(data['channel']),
    title: text(content['title']) ?? text(data['title']),
    body: text(content['body']) ?? text(data['body']),
  );
  return {...data, 'content': content};
}

/// The notification id for a push, always one awesome accepts.
///
/// [flat] wins over [nested], matching every other field [contentFromData]
/// reads. With neither, the id is derived from what the notification says, so
/// the same alert sent twice still replaces itself rather than stacking.
int _resolveNotificationId({
  required Object? flat,
  required Object? nested,
  required String? channelKey,
  required String? title,
  required String? body,
}) =>
    _asNotificationId(flat) ??
    _asNotificationId(nested) ??
    _stableId('${channelKey ?? ''}\n${title ?? ''}\n${body ?? ''}');

/// Maps a payload id into the positive signed 31-bit range awesome accepts.
///
/// awesome validates ids against the **signed 32-bit** range and throws —
/// killing the whole notification — on anything wider. The producer computes
/// its id as a 40-bit hex slice (`parseInt(md5slice, 16)`), so oversized ids
/// are the common case, not the edge.
///
/// They used to be treated as absent and fall back to a fixed id, which made
/// every such push share one slot in the shade: an EEW, a 震度速報 and a
/// weather alert arriving together each replaced the one before, and only the
/// last survived. Keeping the low 31 bits instead keeps what the id is *for* —
/// one alert, one slot, the same slot when the same alert is resent — and the
/// producer's ids are hash slices, so their low bits are as well spread as the
/// whole. Positive, so a server alert can never land on the negative ids the
/// test notifications reserve for themselves.
///
/// A non-numeric id is hashed rather than dropped, for the same reason.
int? _asNotificationId(Object? value) => switch (value) {
  final int v => v & 0x7FFFFFFF,
  final String s when s.isEmpty => null,
  final String s => switch (int.tryParse(s)) {
    final int v => v & 0x7FFFFFFF,
    null => _stableId(s),
  },
  _ => null,
};

/// A deterministic positive 31-bit id for [text] — 32-bit FNV-1a over its
/// UTF-8 bytes, masked.
///
/// Not `String.hashCode`: nothing promises that is the same in the background
/// isolate that draws a push and the next process that replaces it, and a
/// notification id that moves between them is two notifications.
int _stableId(String text) {
  var hash = 0x811C9DC5;
  for (final byte in utf8.encode(text)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF;
}
