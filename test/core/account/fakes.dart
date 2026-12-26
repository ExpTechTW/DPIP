import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dpip/core/account/account_auth_api.dart';
import 'package:dpip/core/account/account_controller.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/dio_client.dart';
import 'package:dpip/core/network/region_selection.dart';
import 'package:dpip/core/platform/secret_store.dart';
import 'package:dpip/core/platform/web_auth.dart';
import 'package:dpip/core/settings/settings_store.dart';

/// The OAuth server, checking what the real one checks.
class FakeAuthServer implements HttpClientAdapter {
  final Map<String, ({String challenge, String redirect})> _codes = {};

  /// The tokens that still work.
  final Set<String> tokens = {};
  final List<RequestOptions> seen = [];

  String email = 'user@example.com';
  int _issued = 0;

  /// Requests to paths ending in one of these fail to connect.
  final Set<String> unreachable = {};

  /// Paths whose answer breaks off halfway.
  final Set<String> cutOff = {};

  /// Answers the token endpoint with this instead, when set.
  (int, Map<String, Object?>)? tokenAnswer;

  /// What the user approving [page] sends back.
  Uri approve(Uri page) {
    final query = page.queryParameters;
    assert(query['code_challenge_method'] == 'S256');
    final code = 'code-${++_issued}';
    _codes[code] = (
      challenge: query['code_challenge']!,
      redirect: query['redirect_uri']!,
    );
    return callback(page, {'code': code});
  }

  /// A callback for [page] carrying its own `state` and [answer].
  static Uri callback(Uri page, Map<String, String> answer) =>
      Uri.parse(page.queryParameters['redirect_uri']!).replace(
        queryParameters: {...answer, 'state': page.queryParameters['state']!},
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    final path = options.uri.path;
    if (unreachable.any(path.endsWith)) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (cutOff.any(path.endsWith)) {
      return ResponseBody(
        Stream.error(const HttpException('connection closed')),
        200,
      );
    }
    final body = requestStream == null
        ? ''
        : utf8.decode([await for (final chunk in requestStream) ...chunk]);
    final form = Uri.splitQueryString(body);
    final (status, json) = switch (path.split('/').last) {
      'token' => tokenAnswer ?? _token(form),
      'userinfo' => _userInfo(options.headers['Authorization']),
      'revoke' => (200, {'ok': tokens.remove(form['token']) || true}),
      _ => (404, <String, Object?>{}),
    };
    return ResponseBody.fromString(
      status == 401 ? '' : jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        'etag': ['"should-not-be-cached"'],
      },
    );
  }

  (int, Map<String, Object?>) _token(Map<String, String> form) {
    final code = _codes.remove(form['code']);
    final proof = base64Url
        .encode(sha256.convert(ascii.encode(form['code_verifier']!)).bytes)
        .replaceAll('=', '');
    if (code == null ||
        code.challenge != proof ||
        code.redirect != form['redirect_uri'] ||
        form['client_id'] != AccountAuthApi.clientId ||
        form['grant_type'] != 'authorization_code') {
      return (400, {'error': 'invalid_grant'});
    }
    final token = 'et_$_issued';
    tokens.add(token);
    return (200, {'access_token': token, 'token_type': 'Bearer'});
  }

  (int, Map<String, Object?>) _userInfo(Object? authorization) =>
      tokens.contains('$authorization'.replaceFirst('Bearer ', ''))
      ? (200, {'sub': '42', 'email': email})
      : (401, const {});

  @override
  void close({bool force = false}) {}
}

/// A browser that answers with [onPage]; closing the page is null.
class FakeWebAuth implements WebAuth {
  Future<Uri?> Function(Uri page) onPage = (_) async => null;
  Uri? launchCallback;

  @override
  Future<Uri?> authenticate(Uri page, {required String callbackScheme}) =>
      onPage(page);

  @override
  Future<Uri?> takeLaunchCallback() async {
    final callback = launchCallback;
    launchCallback = null;
    return callback;
  }
}

class FakeSecretStore implements SecretStore {
  final Map<SecretKey, String> values = {};
  final Set<SecretKey> refuseWrites = {};

  @override
  Future<String?> read(SecretKey key) async => values[key];

  @override
  Future<void> write(SecretKey key, String value) async {
    if (refuseWrites.contains(key)) throw StateError('refused');
    values[key] = value;
  }

  @override
  Future<void> delete(SecretKey key) async => values.remove(key);
}

/// One phone: what it keeps, and the app running on it.
class AccountHarness {
  final server = FakeAuthServer();
  final browser = FakeWebAuth();
  final secrets = FakeSecretStore();
  SettingsStore settings = SettingsStore.inMemory();

  late AccountController controller = start();

  /// Starts the app again over what is saved.
  AccountController start() {
    final dio = createDio()..httpClientAdapter = server;
    return controller = AccountController(
      settings: settings,
      secrets: secrets,
      auth: AccountAuthApi(ApiClient(dio, RegionSelection(settings))),
      webAuth: browser,
    );
  }

  Future<void> signIn() {
    browser.onPage = (page) async => server.approve(page);
    return controller.signIn();
  }
}

/// Waits for work nobody hands back a future for.
Future<void> until(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 10)) {
      throw StateError('still not done');
    }
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}
