/// The app's one answer to "is an ExpTech account signed in here?".
///
/// Signing in is always optional. Nothing that warns, maps or forecasts may
/// wait for it or change without it, and the token must never go onto the
/// shared realtime connection: the server refuses the whole connection for a
/// token it no longer accepts, and the earthquake warnings travel on it.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dpip/core/account/account.dart';
import 'package:dpip/core/account/account_auth_api.dart';
import 'package:dpip/core/account/sign_in_request.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/secret_store.dart';
import 'package:dpip/core/platform/web_auth.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';

/// Whether the app offers signing in at all.
///
/// Not in a release build yet. The server has to accept the `dpip` client
/// first, and both stores require that an account made from the app can be
/// deleted from it. Remove this once both are live.
const bool accountSignInOffered = !kReleaseMode;

class AccountController extends ChangeNotifier {
  AccountController({
    required this._settings,
    required this._secrets,
    required this._auth,
    required this._webAuth,
  });

  final SettingsStore _settings;
  final SecretStore _secrets;
  final AccountAuthApi _auth;
  final WebAuth _webAuth;

  Future<void>? _loading;
  bool _disposed = false;
  String? _token;

  /// The signed-in account, or null.
  Account? get account => _account;
  Account? _account;

  /// Whether the saved sign-in has been read. Until then a null [account] says
  /// nothing.
  bool get isLoaded => _loaded;
  bool _loaded = false;

  /// Whether a sign-in or sign-out is running.
  bool get isBusy => _busy;
  bool _busy = false;

  /// What went wrong last, until the next attempt.
  AccountFailure? get failure => _failure;
  AccountFailure? _failure;

  /// Reads the saved sign-in, once. Cheap to call again.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = await _secrets.read(SecretKey.accountSession);
    final session = saved == null ? null : _Session.tryDecode(saved);
    if (_settings.getBool(SettingKeys.accountSignedIn) ?? false) {
      if (session != null) {
        _token = session.token;
        _account = session.account;
      } else {
        // Restored onto another phone: settings travel in a backup, the token
        // does not. Or saved in a form this version cannot read.
        await _settings.remove(SettingKeys.accountSignedIn);
        if (saved != null) await _deleteSession();
      }
    } else if (saved != null) {
      // The Keychain outlives the app on iOS, the settings do not. Whoever
      // installs the app again starts signed out.
      Log.info('account: dropping the sign-in of an earlier install');
      await _deleteSession();
      if (session != null) unawaited(_revoke(session.token));
    }
    _loaded = true;
    _notify();
  }

  /// Opens the sign-in page and signs in with what it answers. The outcome is
  /// [account] or [failure]; closing the page leaves both null.
  Future<void> signIn() => _run(() async {
    if (_account != null) return;
    final request = SignInRequest.create();
    try {
      // Kept outside memory for the whole visit to the browser: see [resume].
      await _writeSecret(SecretKey.accountPendingSignIn, request.encode());
      final callback = await _webAuth.authenticate(
        _auth.signInPage(request),
        callbackScheme: AccountAuthApi.callbackScheme,
      );
      if (callback != null) await _complete(request, callback);
    } on WebAuthUnavailable {
      throw const AccountException(AccountFailure.noBrowser);
    } finally {
      await _forgetPending();
    }
  });

  /// Finishes a sign-in whose answer started the app, after Android ended it
  /// while the user was in the browser. Returns whether there was one, without
  /// waiting for it, so the caller can show the account page meanwhile.
  Future<bool> resume() async {
    final callback = await _webAuth.takeLaunchCallback();
    if (callback == null) return false;
    final pending = await _secrets.read(SecretKey.accountPendingSignIn);
    final request = pending == null ? null : SignInRequest.tryDecode(pending);
    // Not one of ours: any app can open a callback URL.
    if (request == null) return false;
    unawaited(
      _run(() async {
        await _forgetPending();
        if (_account == null) await _complete(request, callback);
      }),
    );
    return true;
  }

  Future<void> _complete(SignInRequest request, Uri callback) async {
    final Map<String, String> answer;
    try {
      answer = callback.queryParameters;
    } on FormatException {
      // `%FF` is a valid URL but not text, and any app can send one.
      throw const AccountException(
        AccountFailure.rejected,
        'unreadable callback',
      );
    }
    if (answer['state'] != request.state) {
      throw const AccountException(
        AccountFailure.rejected,
        'callback belongs to another attempt',
      );
    }
    if (answer['error'] case final error?) {
      // Pressing "deny" is a choice, not a failure.
      if (error == 'access_denied') return;
      throw AccountException(
        error == 'server_error'
            ? AccountFailure.server
            : AccountFailure.rejected,
        'authorize: $error',
      );
    }
    final code = answer['code'];
    if (code == null || code.isEmpty) {
      throw const AccountException(AccountFailure.rejected, 'no code');
    }

    final token = await _auth.exchange(code, request);
    try {
      final account = await _auth.account(token);
      if (account == null) {
        throw const AccountException(
          AccountFailure.server,
          'a new token was refused',
        );
      }
      await _writeSecret(
        SecretKey.accountSession,
        _Session(token, account).encode(),
      );
      // Last: a token without this mark is discarded by the next [load].
      await _settings.setBool(SettingKeys.accountSignedIn, true);
      _token = token;
      _account = account;
      Log.info('account: signed in');
    } on Object {
      // The server has handed out a token nobody will use. It does not expire,
      // and each one takes a place in the account's limited list.
      unawaited(_revoke(token));
      rethrow;
    }
  }

  /// Signs out on this phone at once, then ends the token at the server.
  /// Returns false when the server could not be told, so the page can say the
  /// token is still valid there.
  Future<bool> signOut() async {
    String? token;
    await _run(() async {
      token = _token;
      await _forgetSession();
      Log.info('account: signed out');
    });
    return switch (token) {
      null => true,
      final token => _revoke(token),
    };
  }

  /// Asks the server whether the sign-in still holds and picks up a changed
  /// email. An unreachable server changes nothing.
  Future<void> refresh() async {
    await load();
    final token = _token;
    if (token == null || _busy) return;
    final Account? current;
    try {
      current = await _auth.account(token);
    } on AccountException catch (error) {
      Log.warning('account: not refreshed ($error)');
      return;
    }
    // Signed out, or in as someone else, while the answer was on its way.
    if (_token != token || _busy) return;
    if (current == null) {
      Log.info('account: the server no longer accepts this sign-in');
      await _forgetSession();
      _failure = AccountFailure.expired;
      _notify();
    } else if (current != _account) {
      _account = current;
      _notify();
      try {
        await _writeSecret(
          SecretKey.accountSession,
          _Session(token, current).encode(),
        );
      } on AccountException {
        // The old email comes back at the next launch and is corrected again.
      }
    }
  }

  /// One sign-in or sign-out at a time, its failure kept for the page.
  Future<void> _run(Future<void> Function() body) async {
    await load();
    if (_busy) return;
    _busy = true;
    _failure = null;
    _notify();
    try {
      await body();
    } on AccountException catch (error) {
      Log.warning('account: $error');
      _failure = error.failure;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _writeSecret(SecretKey key, String value) async {
    try {
      await _secrets.write(key, value);
    } on Object {
      // Already logged by the store, without the value.
      throw const AccountException(AccountFailure.storage);
    }
  }

  Future<void> _forgetSession() async {
    _token = null;
    _account = null;
    // The mark first: if the deletion is refused, the next launch sees a token
    // without one and tries again.
    await _settings.remove(SettingKeys.accountSignedIn);
    await _deleteSession();
  }

  Future<void> _deleteSession() => _deleteSecret(SecretKey.accountSession);

  Future<void> _forgetPending() =>
      _deleteSecret(SecretKey.accountPendingSignIn);

  Future<void> _deleteSecret(SecretKey key) async {
    try {
      await _secrets.delete(key);
    } on Object {
      // Logged by the store.
    }
  }

  Future<bool> _revoke(String token) async {
    try {
      await _auth.revoke(token);
      return true;
    } on AccountException catch (error) {
      Log.warning('account: token not revoked ($error)');
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What the key storage holds. The email is in it rather than in the settings:
/// those are copied into iCloud and device backups.
class _Session {
  const _Session(this.token, this.account);

  static _Session? tryDecode(String text) {
    try {
      if (jsonDecode(text) case {
        'token': final String token,
        'id': final String id,
        'email': final String email,
      }) {
        return _Session(token, Account(id: id, email: email));
      }
    } on FormatException {
      // Falls through: an unreadable session is no session.
    }
    return null;
  }

  final String token;
  final Account account;

  String encode() =>
      jsonEncode({'token': token, 'id': account.id, 'email': account.email});
}
