/// The notify server's daily ping: a push with nothing in it for the app.
///
/// It goes to every device at 08:00 for one reason — APNs and FCM answer a
/// push to an uninstalled app by reporting its token dead, and the server
/// stops sending to it. Neither service reports anything without a push to
/// answer, so one is sent. On Android it is a data-only `{"type":"ping"}`;
/// on iOS a background push, `content-available` and `type` and nothing
/// else. Both reach the app's entry points like any other data push.
///
/// So every entry point drops it first, before Live Update, before Live
/// Activity, before the ordinary alert path: no notification, no native call,
/// no request, no write. Eighty thousand phones get it within minutes; any
/// work it started would land on the backend all at once, every day. iOS
/// answers it natively before Flutter sees it (`PingPush.swift`) — this is
/// the Dart side's copy, for Android and for any path that reaches Dart.
library;

/// The `type` the server's ping carries. Defined once; the Swift side
/// (`PingPush.type`) holds its own copy, which its tests pin.
const String pingPushType = 'ping';

/// Whether a push's [data] is the server's ping.
///
/// An exact match on `type` and nothing else: a real alert never carries
/// `type: ping`, and anything less exact risks dropping one.
bool isPingPush(Map<Object?, Object?>? data) => data?['type'] == pingPushType;
