import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/changelog/data/store_update_repository_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.exptech.dpip/store_update');
  late StoreUpdateRepositoryImpl repository;
  late Dio dio;
  dynamic payload;
  String? country;
  int requests = 0;
  Object? playResult;

  setUp(() {
    requests = 0;
    country = 'TW';
    playResult = {'versionCode': 1200};
    payload = {
      'results': [
        {
          'trackId': 6468026362,
          'bundleId': 'com.exptech.dpip.dpip',
          'version': '26.5',
          'currentVersionReleaseDate': '2026-11-03T10:00:00Z',
          'minimumOsVersion': '15.0',
        },
      ],
    };
    dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          expect(options.uri.host, 'itunes.apple.com');
          expect(options.queryParameters['country'], 'tw');
          handler.resolve(Response(requestOptions: options, data: payload));
        },
      ),
    );
    repository = StoreUpdateRepositoryImpl(
      ApiClient(dio, RegionSelection(SettingsStore.inMemory())),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getStoreCountry') return country;
          if (call.method == 'getAvailableUpdate') return playResult;
          throw MissingPluginException();
        });
  });

  tearDown(() {
    dio.close(force: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('uses account storefront and parses Apple release timestamp', () async {
    final update = (await repository.appStore(
      bundleId: 'com.exptech.dpip.dpip',
    )).valueOrNull;
    expect(update?.version, '26.5');
    expect(update?.releasedAt, DateTime.utc(2026, 11, 3, 10));
    expect(update?.minimumOsVersion, '15.0');
  });

  test(
    'names the version the way the app does, not as Apple lists it',
    () async {
      ((payload as Map)['results'] as List).first['version'] = '26.5.0';
      expect(
        (await repository.appStore(bundleId: 'com.exptech.dpip.dpip'))
            .valueOrNull
            ?.version,
        '26.5',
      );
    },
  );

  test('accepts Apple text/javascript JSON', () async {
    payload = jsonEncode(payload);
    expect(
      (await repository.appStore(bundleId: 'com.exptech.dpip.dpip'))
          .valueOrNull
          ?.version,
      '26.5',
    );
  });

  test('does not guess a region when storefront is unavailable', () async {
    country = null;
    expect(
      (await repository.appStore(bundleId: 'com.exptech.dpip.dpip'))
          .valueOrNull,
      isNull,
    );
    expect(requests, 0);
  });

  test('rejects a different bundle', () async {
    expect(
      (await repository.appStore(bundleId: 'other.app')).valueOrNull,
      isNull,
    );
  });

  test('missing or malformed lookup is silent', () async {
    for (final body in [
      null,
      {},
      {'results': []},
      {
        'results': [null],
      },
    ]) {
      payload = body;
      expect(
        (await repository.appStore(bundleId: 'com.exptech.dpip.dpip'))
            .valueOrNull,
        isNull,
      );
    }
  });

  test('Play exposes only the actual available build code', () async {
    expect((await repository.playStore()).valueOrNull?.buildCode, 1200);
    expect(requests, 0);
    playResult = null;
    expect((await repository.playStore()).valueOrNull, isNull);
  });

  // A signed-out App Store, a storefront Apple's lookup cannot name, or a
  // Play that does not own this install: states that hold on every launch.
  // They are "no update", not failures to report.
  for (final code in [
    'storefront_unavailable',
    'storefront_country_invalid',
    'store_unavailable',
  ]) {
    test('the expected refusal $code is no update, not a failure', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: code);
          });
      final appStore = await repository.appStore(
        bundleId: 'com.exptech.dpip.dpip',
      );
      final play = await repository.playStore();
      expect(appStore.failureOrNull, isNull);
      expect(appStore.valueOrNull, isNull);
      expect(play.failureOrNull, isNull);
      expect(play.valueOrNull, isNull);
      expect(requests, 0);
    });
  }

  test('native errors become failures, not GitHub fallbacks', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          throw PlatformException(code: 'unavailable');
        });
    expect((await repository.playStore()).failureOrNull, isNotNull);
    expect(
      (await repository.appStore(bundleId: 'com.exptech.dpip.dpip'))
          .failureOrNull,
      isNotNull,
    );
    expect(requests, 0);
  });
}
