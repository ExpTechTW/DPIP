/// The ping is recognised by an exact `type`, and by nothing looser: a push
/// mistaken for it is an alert that is silently dropped.
library;

import 'package:dpip/core/notifications/push/ping_push.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the type the server sends', () {
    expect(pingPushType, 'ping');
  });

  test('a ping, as either platform delivers it', () {
    expect(isPingPush(const {'type': 'ping'}), isTrue);
    expect(
      isPingPush(const {
        'aps': {'content-available': 1},
        'type': 'ping',
      }),
      isTrue,
    );
  });

  test('anything else is not', () {
    expect(isPingPush(null), isFalse);
    expect(isPingPush(const {}), isFalse);
    expect(isPingPush(const {'type': 'Ping'}), isFalse);
    expect(isPingPush(const {'type': 'ping '}), isFalse);
    expect(isPingPush(const {'type': 'eew'}), isFalse);
    expect(isPingPush(const {'type': null}), isFalse);
    expect(isPingPush(const {'type': 1}), isFalse);
    expect(isPingPush(const {'ping': 'type'}), isFalse);
    expect(
      isPingPush(const {
        'channel': 'eew_alert-important-v2',
        'title': '緊急地震速報',
        'body': '花蓮縣近海',
      }),
      isFalse,
    );
  });
}
