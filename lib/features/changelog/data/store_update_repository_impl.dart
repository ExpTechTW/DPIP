import 'dart:convert';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/api_exception.dart';
import 'package:dpip/features/changelog/domain/store_update_check.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';
import 'package:dpip/features/changelog/domain/update_destination.dart';
import 'package:flutter/services.dart';

class StoreUpdateRepositoryImpl implements StoreUpdateRepository {
  const StoreUpdateRepositoryImpl(this._client);

  final ApiClient _client;
  static const _channel = MethodChannel('com.exptech.dpip/store_update');

  /// Native answers that mean "no update for this install", not a fault.
  ///
  /// Each is an ordinary state of a real phone that lasts for every launch
  /// while it holds, so reporting it as an error would file the same
  /// non-fatal launch after launch:
  ///
  /// * `storefront_unavailable` — no App Store account is signed in.
  /// * `storefront_country_invalid` — the account's storefront has no ISO
  ///   alpha-2 code for Apple's lookup (Kosovo, `XKS`).
  /// * `store_unavailable` — Play does not own this install, or the device
  ///   has no Play Store or no update API (`StoreUpdateChannel.kt`).
  static const _noUpdateCodes = {
    'storefront_unavailable',
    'storefront_country_invalid',
    'store_unavailable',
  };

  /// [ask], with an expected refusal ([_noUpdateCodes]) read as no update.
  static Future<T?> _quietly<T>(Future<T?> Function() ask) async {
    try {
      return await ask();
    } on PlatformException catch (error) {
      if (!_noUpdateCodes.contains(error.code)) rethrow;
      Log.debug('store update: the store has none for us (${error.code})');
      return null;
    }
  }

  @override
  Future<Result<StoreUpdate?>> appStore({required String bundleId}) =>
      guardResult(() async {
        final country = await _quietly(
          () => _channel.invokeMethod<String>('getStoreCountry'),
        );
        if (country == null || !RegExp(r'^[A-Za-z]{2}$').hasMatch(country)) {
          return null;
        }
        final raw = await _client.getAbsolute(
          'https://itunes.apple.com/lookup',
          query: {'id': '$appStoreId', 'country': country.toLowerCase()},
        );
        // Apple's lookup sometimes uses text/javascript rather than JSON.
        final body = raw is String ? jsonDecode(raw) : raw;
        if (body is! Map || body['results'] is! List) return null;
        for (final item in body['results'] as List) {
          if (item is! Map ||
              item['trackId'] != appStoreId ||
              item['bundleId'] != bundleId) {
            continue;
          }
          final version = item['version'];
          final date = item['currentVersionReleaseDate'];
          if (version is! String || date is! String) return null;
          final minimumOs = item['minimumOsVersion'];
          return StoreUpdate(
            // `26.4.0` from Apple is the app's `26.4`: shown and saved as such.
            version: trimStoreVersion(version),
            releasedAt: DateTime.tryParse(date),
            minimumOsVersion: minimumOs is String ? minimumOs : null,
          );
        }
        return null;
      });

  @override
  Future<Result<StoreUpdate?>> playStore() => guardResult(() async {
    final result = await _quietly(
      () => _channel.invokeMapMethod<String, dynamic>('getAvailableUpdate'),
    );
    final code = result?['versionCode'];
    return code is int && code > 0 ? StoreUpdate(buildCode: code) : null;
  });
}
