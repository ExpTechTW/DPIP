import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/events/data/event_api.dart';

/// Synthetic card using the fixed-offset expiry reported in PR #763.
/// Keep the server's numeric examples in events_v2 unchanged.
const wireWarning = <String, Object?>{
  'id': 71,
  'serial': 1,
  'kind': 'issue',
  'type': 'heavy-rain',
  'hazard': 'heavy_rain',
  'status': 1,
  'author': 'test',
  'lang': 'en',
  'title': 'Test advisory',
  'subtitle': 'Synthetic',
  'send': 1797931380000,
  'expires': '2026-12-22 17:23:10 UTC+8',
  'hasPolygon': false,
};

/// Only replace the HTTP transport. Dio must decode the bytes, and the real
/// API must decide whether the list is complete before it reaches Home.
class EventFeed implements HttpClientAdapter {
  EventFeed(this.cards);

  List<Map<String, Object?>> cards;
  final paths = <String>[];
  Completer<void>? gate;
  int status = 200;

  late final api = EventApi(
    ApiClient(
      Dio()..httpClientAdapter = this,
      RegionSelection(SettingsStore.inMemory()),
    ),
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.uri.path);
    final response = ResponseBody.fromString(
      jsonEncode({'lang': 'en', 'cards': cards}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
    if (gate case final pending?) await pending.future;
    return response;
  }

  @override
  void close({bool force = false}) {}
}
