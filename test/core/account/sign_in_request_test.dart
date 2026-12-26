import 'package:dpip/core/account/sign_in_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the challenge matches RFC 7636 appendix B', () {
    const request = SignInRequest(
      verifier: 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk',
      state: 's',
    );
    expect(request.challenge, 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
  });

  test('every attempt is new, and needs no URL escaping', () {
    final first = SignInRequest.create();
    final second = SignInRequest.create();
    expect(first.verifier, isNot(second.verifier));
    expect(first.state, isNot(second.state));
    expect(first.verifier.length, inInclusiveRange(43, 128));
    for (final value in [first.verifier, first.state, first.challenge]) {
      expect(value, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
    }
  });

  test('survives being stored; anything else reads as none', () {
    final request = SignInRequest.create();
    final back = SignInRequest.tryDecode(request.encode())!;
    expect((back.verifier, back.state), (request.verifier, request.state));
    for (final bad in ['', 'x', '[]', '{}', '{"verifier":1,"state":"s"}']) {
      expect(SignInRequest.tryDecode(bad), isNull, reason: bad);
    }
  });
}
