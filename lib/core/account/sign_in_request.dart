/// One sign-in attempt's secrets: the PKCE verifier and the `state` value.
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// What the app has to remember between opening the sign-in page and hearing
/// back from it.
///
/// The app cannot keep a client secret, so PKCE (RFC 7636) stands in for one:
/// only the [challenge] leaves the phone, and a stolen authorization code is
/// worth nothing without the [verifier] it was made from. [state] proves that
/// an answer belongs to this attempt and not to one somebody else started.
class SignInRequest {
  const SignInRequest({required this.verifier, required this.state});

  /// Fresh random values. 32 bytes encode to 43 characters, RFC 7636's minimum.
  factory SignInRequest.create([Random? random]) {
    final source = random ?? Random.secure();
    String token(int bytes) =>
        _base64Url([for (var i = 0; i < bytes; i++) source.nextInt(256)]);
    return SignInRequest(verifier: token(32), state: token(16));
  }

  /// Reads back [encode]; null when [text] is not one.
  static SignInRequest? tryDecode(String text) {
    try {
      if (jsonDecode(text) case {
        'verifier': final String verifier,
        'state': final String state,
      }) {
        return SignInRequest(verifier: verifier, state: state);
      }
    } on FormatException {
      // Falls through: an unreadable request is no request.
    }
    return null;
  }

  final String verifier;
  final String state;

  /// `BASE64URL(SHA256(verifier))`, without padding.
  String get challenge =>
      _base64Url(sha256.convert(ascii.encode(verifier)).bytes);

  String encode() => jsonEncode({'verifier': verifier, 'state': state});

  static String _base64Url(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}
