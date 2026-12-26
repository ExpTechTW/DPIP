/// ExpTech's OAuth 2 server, as this app uses it: the authorization-code flow
/// with PKCE, for a public client.
///
/// Nothing here logs a URL's query, a code or a token.
library;

import 'dart:convert';
import 'dart:io' show IOException;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/account/account.dart';
import 'package:dpip/core/account/sign_in_request.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/api_paths.dart';

class AccountAuthApi {
  const AccountAuthApi(this._api);

  /// This app's registration at the server. Public, not a secret.
  static const clientId = 'dpip';

  /// Its own scheme, not the `dpip://` the iOS Widget's links use.
  static const callbackScheme = 'com.exptech.dpip';

  /// The server compares this with the registered value character by character.
  static const redirectUri = '$callbackScheme://oauth/callback';

  /// The slowest answer worth waiting for on a page the user is looking at.
  static const _timeout = Duration(seconds: 15);

  /// Every answer here is a short JSON object.
  static const _maxBody = 64 * 1024;

  final ApiClient _api;

  /// The page to open. No `scope`: the first version reads who the user is and
  /// nothing else, and a permission is asked for when a feature needs it.
  Uri signInPage(SignInRequest request) =>
      Uri.parse('${ApiPaths.accountOrigin}${ApiPaths.oauthAuthorize}').replace(
        queryParameters: {
          'response_type': 'code',
          'client_id': clientId,
          'redirect_uri': redirectUri,
          'code_challenge': request.challenge,
          'code_challenge_method': 'S256',
          'state': request.state,
        },
      );

  /// Trades the authorization [code] for a token. The token does not expire:
  /// it works until [revoke], or until the user deletes it on the web.
  Future<String> exchange(String code, SignInRequest request) async {
    final (status, body) = await _send(
      ApiPaths.oauthToken,
      form: {
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'client_id': clientId,
        'code_verifier': request.verifier,
      },
    );
    if (status == 200) {
      if (body case {'access_token': final String token} when token != '') {
        return token;
      }
      throw const AccountException(AccountFailure.server, 'no token in answer');
    }
    final error = body?['error'];
    throw AccountException(switch (status) {
      403 when error == 'too_many_tokens' => AccountFailure.tooManyTokens,
      429 || >= 500 => AccountFailure.server,
      _ => AccountFailure.rejected,
    }, 'token: HTTP $status $error');
  }

  /// Who [token] belongs to, or null when the server no longer accepts it.
  Future<Account?> account(String token) async {
    final (status, body) = await _send(
      ApiPaths.oauthUserInfo,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (status == 401) return null;
    if (status == 200) {
      if (body case {'sub': final String id} when id != '') {
        return Account(
          id: id,
          email: switch (body['email']) {
            final String email => email,
            _ => '',
          },
        );
      }
    }
    throw AccountException(AccountFailure.server, 'userinfo: HTTP $status');
  }

  /// Ends [token] at the server. A token that is already gone is not an error.
  Future<void> revoke(String token) async {
    final (status, _) = await _send(
      ApiPaths.oauthRevoke,
      form: {'token': token},
    );
    if (status != 200) {
      throw AccountException(AccountFailure.server, 'revoke: HTTP $status');
    }
  }

  /// POSTs [form], or GETs when there is none. Streamed so that the answer is
  /// never written to the ETag cache: it holds a token or an email address.
  Future<(int, Map<String, Object?>?)> _send(
    String path, {
    Map<String, String>? form,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _api.streamAbsolute(
        '${ApiPaths.accountOrigin}$path',
        method: form == null ? 'GET' : 'POST',
        data: form == null ? null : Uri(queryParameters: form).query,
        headers: {
          if (form != null) 'Content-Type': 'application/x-www-form-urlencoded',
          ...?headers,
        },
        idleTimeout: _timeout,
      );
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.data!.stream) {
        bytes.add(chunk);
        if (bytes.length > _maxBody) break;
      }
      return (response.statusCode ?? 0, _decode(bytes.takeBytes()));
    } on DioException catch (error) {
      throw AccountException(AccountFailure.network, error.type.name);
    } on IOException {
      // The connection broke while the answer was being read, which Dio passes
      // on as it is.
      throw const AccountException(AccountFailure.network, 'answer cut off');
    }
  }

  /// The JSON object in [bytes]; null when it is anything else, which the
  /// callers treat as an answer without the field they need.
  static Map<String, Object?>? _decode(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }
}
