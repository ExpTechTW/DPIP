import 'dart:async';

import 'package:dpip/core/account/account.dart';
import 'package:dpip/core/account/account_auth_api.dart';
import 'package:dpip/core/platform/secret_store.dart';
import 'package:dpip/core/platform/web_auth.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const _user = Account(id: '42', email: 'user@example.com');

void main() {
  late AccountHarness phone;

  setUp(() => phone = AccountHarness());

  void expectSignedOut({AccountFailure? failure}) {
    expect(phone.controller.account, isNull);
    expect(phone.controller.failure, failure);
    expect(phone.controller.isBusy, isFalse);
    expect(phone.secrets.values, isEmpty);
    expect(phone.settings.getBool(SettingKeys.accountSignedIn), isNull);
  }

  test('signs in, and is still signed in at the next launch', () async {
    await phone.signIn();
    expect(phone.controller.account, _user);
    expect(phone.controller.failure, isNull);
    // The attempt's own secrets are gone, the token is in key storage.
    expect(phone.secrets.values.keys, [SecretKey.accountSession]);

    phone.start();
    expect(phone.controller.isLoaded, isFalse);
    await phone.controller.load();
    expect(phone.controller.account, _user);
  });

  test('asks for no permission and sends no secret to the page', () async {
    late Uri page;
    phone.browser.onPage = (url) async {
      page = url;
      return null;
    };
    await phone.controller.signIn();
    expect(page.origin, 'https://manager.exptech.com.tw');
    expect(page.queryParameters.keys, isNot(contains('scope')));
    expect(page.queryParameters.keys, isNot(contains('code_verifier')));
    expect(
      page.queryParameters['redirect_uri'],
      'com.exptech.dpip://oauth/callback',
    );
  });

  test('closing the page is not an error', () async {
    await phone.controller.signIn();
    expectSignedOut();
  });

  test('refusing on the page is not an error either', () async {
    phone.browser.onPage = (page) async =>
        FakeAuthServer.callback(page, {'error': 'access_denied'});
    await phone.controller.signIn();
    expectSignedOut();
  });

  test('a callback from another attempt is refused', () async {
    phone.browser.onPage = (page) async => phone.server
        .approve(page)
        .replace(queryParameters: {'code': 'code-1', 'state': 'someone-else'});
    await phone.controller.signIn();
    expectSignedOut(failure: AccountFailure.rejected);
    expect(phone.server.seen, isEmpty, reason: 'the code must not be used');
  });

  test('a callback that is not text is refused', () async {
    phone.browser.onPage = (_) async =>
        Uri.parse('${AccountAuthApi.redirectUri}?code=1&state=%FF');
    await phone.controller.signIn();
    expectSignedOut(failure: AccountFailure.rejected);
    expect(phone.server.seen, isEmpty);
  });

  test('each way of failing has its own reason', () async {
    phone.browser.onPage = (_) async => throw const WebAuthUnavailable();
    await phone.controller.signIn();
    expectSignedOut(failure: AccountFailure.noBrowser);

    phone.browser.onPage = (page) async =>
        FakeAuthServer.callback(page, {'error': 'server_error'});
    await phone.controller.signIn();
    expectSignedOut(failure: AccountFailure.server);

    for (final (status, error, failure) in [
      (400, 'invalid_grant', AccountFailure.rejected),
      (401, 'invalid_client', AccountFailure.rejected),
      (403, 'too_many_tokens', AccountFailure.tooManyTokens),
      (429, '', AccountFailure.server),
      (500, 'server_error', AccountFailure.server),
      (200, 'no token here', AccountFailure.server),
    ]) {
      phone.server.tokenAnswer = (status, {'error': error});
      await phone.signIn();
      expectSignedOut(failure: failure);
    }
    phone.server.tokenAnswer = null;

    phone.server.unreachable.add('/token');
    await phone.signIn();
    expectSignedOut(failure: AccountFailure.network);

    phone.server.unreachable.clear();
    phone.server.cutOff.add('/token');
    await phone.signIn();
    expectSignedOut(failure: AccountFailure.network);
    phone.server.cutOff.clear();

    // The next attempt starts clean.
    await phone.signIn();
    expect(phone.controller.failure, isNull);
    expect(phone.controller.account, _user);
  });

  test('a token that cannot be kept is given back', () async {
    phone.secrets.refuseWrites.add(SecretKey.accountSession);
    await phone.signIn();
    expectSignedOut(failure: AccountFailure.storage);
    await until(() => phone.server.tokens.isEmpty);
  });

  test('a token whose owner cannot be read is given back', () async {
    phone.server.unreachable.add('/userinfo');
    await phone.signIn();
    expectSignedOut(failure: AccountFailure.network);
    await until(() => phone.server.tokens.isEmpty);
  });

  test('signing out ends the token at the server', () async {
    await phone.signIn();
    expect(phone.server.tokens, hasLength(1));
    expect(await phone.controller.signOut(), isTrue);
    expect(phone.server.tokens, isEmpty);
    expectSignedOut();
  });

  test('signing out offline still signs out here, and says so', () async {
    await phone.signIn();
    phone.server.unreachable.add('/revoke');
    expect(await phone.controller.signOut(), isFalse);
    expect(phone.server.tokens, hasLength(1));
    expectSignedOut();
  });

  test('a token deleted on the web signs out here', () async {
    await phone.signIn();
    phone.server.tokens.clear();
    await phone.controller.refresh();
    expectSignedOut(failure: AccountFailure.expired);
  });

  test('an unreachable server does not sign anyone out', () async {
    await phone.signIn();
    phone.server.unreachable.add('/userinfo');
    await phone.controller.refresh();
    expect(phone.controller.account, _user);
    expect(phone.controller.failure, isNull);
  });

  test('a changed email is picked up and kept', () async {
    await phone.signIn();
    phone.server.email = 'new@example.com';
    await phone.controller.refresh();
    expect(phone.controller.account?.email, 'new@example.com');
    await phone.start().load();
    expect(phone.controller.account?.email, 'new@example.com');
  });

  test('installing the app again starts signed out', () async {
    await phone.signIn();
    // The Keychain stays, the settings do not.
    phone.settings = SettingsStore.inMemory();
    phone.start();
    await phone.controller.load();
    expectSignedOut();
    await until(() => phone.server.tokens.isEmpty);
  });

  test('a backup restored onto another phone starts signed out', () async {
    await phone.signIn();
    phone.secrets.values.clear();
    phone.start();
    await phone.controller.load();
    expectSignedOut();
  });

  test('a saved sign-in that cannot be read is dropped', () async {
    await phone.signIn();
    phone.secrets.values[SecretKey.accountSession] = '{"token":';
    phone.start();
    await phone.controller.load();
    expectSignedOut();
  });

  group('an answer that starts the app', () {
    /// Android ends the app while the page is open: the app never hears back.
    Future<Uri> leaveInBrowser() async {
      final page = Completer<Uri>();
      phone.browser.onPage = (url) {
        page.complete(url);
        return Completer<Uri?>().future;
      };
      unawaited(phone.controller.signIn());
      return page.future;
    }

    test('finishes the sign-in', () async {
      phone.browser.launchCallback = phone.server.approve(
        await leaveInBrowser(),
      );
      phone.start();
      expect(await phone.controller.resume(), isTrue);
      await until(() => phone.controller.account != null);
      await until(() => !phone.controller.isBusy);
      expect(phone.controller.account, _user);
      expect(phone.secrets.values.keys, [SecretKey.accountSession]);
    });

    test('is refused when it belongs to nobody', () async {
      phone.browser.launchCallback = Uri.parse(
        '${AccountAuthApi.redirectUri}?code=evil&state=evil',
      );
      expect(await phone.controller.resume(), isFalse);
      expect(phone.server.seen, isEmpty);
    });

    test('is refused when its state is wrong', () async {
      await leaveInBrowser();
      phone.browser.launchCallback = Uri.parse(
        '${AccountAuthApi.redirectUri}?code=evil&state=evil',
      );
      phone.start();
      expect(await phone.controller.resume(), isTrue);
      await until(() => phone.controller.failure != null);
      await until(() => !phone.controller.isBusy);
      expectSignedOut(failure: AccountFailure.rejected);
      expect(phone.server.seen, isEmpty);
    });

    test('an ordinary launch has none', () async {
      expect(await phone.controller.resume(), isFalse);
      expect(phone.controller.isLoaded, isFalse, reason: 'nothing was read');
    });
  });
}
