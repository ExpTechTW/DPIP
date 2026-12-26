import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/crash_sink.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/earthquake/presentation/widgets/cwa_report_image.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _unavailable = 'This CWA product has not been published yet.';
final _firstUrl = Uri.parse('https://example.test/cwa/first.png');
final _secondUrl = Uri.parse('https://example.test/cwa/second.png');

class _Client implements ApiClient {
  final requests = <({String url, CancelToken? token})>[];
  final pending = <Completer<BytePayload>>[];

  @override
  Future<BytePayload> getBytesAbsolute(String url, {CancelToken? cancelToken}) {
    requests.add((url: url, token: cancelToken));
    final result = Completer<BytePayload>();
    pending.add(result);
    return result.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Saver implements ImageSaver {
  final saved = <({Uint8List bytes, String name})>[];

  @override
  Future<Result<void>> ensurePermission() async => const Ok(null);

  @override
  Future<Result<void>> saveToGallery({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'image/png',
  }) async {
    saved.add((bytes: bytes, name: fileName));
    return const Ok(null);
  }
}

class _Sink implements CrashSink {
  final reports = <({Object error, bool fatal})>[];

  @override
  void report(
    Object error,
    StackTrace stackTrace, {
    String? context,
    bool fatal = false,
  }) => reports.add((error: error, fatal: fatal));
}

// Exercise the production fatal-error bridge without hiding test failures.
List<FlutterErrorDetails> _observeErrors(_Sink sink) {
  final previousFlutter = FlutterError.onError;
  final previousPlatform = ui.PlatformDispatcher.instance.onError;
  final previousSink = Log.crashSink;
  Log.crashSink = sink;
  Log.resetErrorRepeats();
  Log.installErrorHandlers();
  final reportFlutter = FlutterError.onError!;
  final errors = <FlutterErrorDetails>[];
  FlutterError.onError = (details) {
    errors.add(details);
    reportFlutter(details);
    previousFlutter?.call(details);
  };
  addTearDown(() {
    FlutterError.onError = previousFlutter;
    ui.PlatformDispatcher.instance.onError = previousPlatform;
    Log.crashSink = previousSink;
    Log.resetErrorRepeats();
  });
  return errors;
}

DioException _httpError(int status) {
  final request = RequestOptions(path: _firstUrl.toString());
  return DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(requestOptions: request, statusCode: status),
  );
}

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 8, 8),
    Paint()..color = const Color(0xFFFF0000),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(8, 8);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Widget _app(_Client client, _Saver saver, {Uri? url}) {
  return Provider<ApiClient>.value(
    value: client,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: CwaReportImage(
          url: url ?? _firstUrl,
          fileName: url == _secondUrl ? 'second.png' : 'first.png',
          unavailableMessage: _unavailable,
          saver: saver,
        ),
      ),
    ),
  );
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(CwaReportImage)));

// Codec work uses real engine tasks, not the widget test's fake clock.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(finder, findsOneWidget);
}

void _expectNoErrors(
  WidgetTester tester,
  List<FlutterErrorDetails> errors,
  _Sink sink,
) {
  expect(errors, isEmpty);
  expect(sink.reports, isEmpty);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('404 shows the custom unavailable state without crash reports', (
    tester,
  ) async {
    final client = _Client();
    final saver = _Saver();
    final sink = _Sink();
    final errors = _observeErrors(sink);
    await tester.pumpWidget(_app(client, saver));
    final l10n = _l10n(tester);
    expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);

    client.pending.single.completeError(_httpError(404));
    await tester.pumpAndSettle();

    expect(find.text(_unavailable), findsOneWidget);
    expect(find.text(l10n.reportDetailImageLoadFailed), findsNothing);
    expect(find.text(l10n.reportDetailImageRetry), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
    expect(saver.saved, isEmpty);
    _expectNoErrors(tester, errors, sink);
  });

  for (final failure in ['timeout', '500']) {
    testWidgets('$failure shows generic load failure, not unavailable', (
      tester,
    ) async {
      final client = _Client();
      final saver = _Saver();
      final sink = _Sink();
      final errors = _observeErrors(sink);
      await tester.pumpWidget(_app(client, saver));
      final l10n = _l10n(tester);

      client.pending.single.completeError(
        failure == '500'
            ? _httpError(500)
            : DioException(
                requestOptions: RequestOptions(path: _firstUrl.toString()),
                type: DioExceptionType.receiveTimeout,
              ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.reportDetailImageLoadFailed), findsOneWidget);
      expect(find.text(_unavailable), findsNothing);
      expect(find.text(l10n.reportDetailImageRetry), findsOneWidget);
      expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
      expect(saver.saved, isEmpty);
      _expectNoErrors(tester, errors, sink);
    });
  }

  testWidgets('corrupt bytes fail generically without a framework fatal', (
    tester,
  ) async {
    final client = _Client();
    final saver = _Saver();
    final sink = _Sink();
    final errors = _observeErrors(sink);
    await tester.pumpWidget(_app(client, saver));
    final l10n = _l10n(tester);

    client.pending.single.complete(
      BytePayload(bytes: Uint8List.fromList([0, 1, 2, 3])),
    );
    await _waitFor(tester, find.text(l10n.reportDetailImageLoadFailed));

    expect(find.text(_unavailable), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
    expect(saver.saved, isEmpty);
    _expectNoErrors(tester, errors, sink);
  });

  testWidgets(
    'retry fetches a missing image again and enables save only when valid',
    (tester) async {
      final bytes = (await tester.runAsync(_png))!;
      final client = _Client();
      final saver = _Saver();
      final sink = _Sink();
      final errors = _observeErrors(sink);
      await tester.pumpWidget(_app(client, saver));
      final l10n = _l10n(tester);
      expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
      client.pending.single.completeError(_httpError(404));
      await tester.pumpAndSettle();
      expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);

      await tester.tap(find.text(l10n.reportDetailImageRetry));
      await tester.pump();
      expect(client.requests.map((request) => request.url), [
        _firstUrl.toString(),
        _firstUrl.toString(),
      ]);
      expect(find.text(_unavailable), findsNothing);
      expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
      expect(saver.saved, isEmpty);

      client.pending.last.complete(BytePayload(bytes: bytes));
      await _waitFor(tester, find.byType(Image));
      expect(find.text(l10n.reportDetailImageLoadFailed), findsNothing);
      expect(find.byTooltip(l10n.reportDetailImageSave), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.reportDetailImageSave));
      await tester.pumpAndSettle();
      expect(saver.saved.single.name, 'first.png');
      expect(saver.saved.single.bytes, orderedEquals(bytes));
      _expectNoErrors(tester, errors, sink);
    },
  );

  for (final lateFailure in [false, true]) {
    testWidgets(
      'disposing a pending download is safe (late failure: $lateFailure)',
      (tester) async {
        final bytes = (await tester.runAsync(_png))!;
        final client = _Client();
        final saver = _Saver();
        final sink = _Sink();
        final errors = _observeErrors(sink);
        await tester.pumpWidget(_app(client, saver));
        final token = client.requests.single.token;
        expect(token, isNotNull);
        expect(token!.isCancelled, isFalse);

        await tester.pumpWidget(const SizedBox.shrink());
        expect(token.isCancelled, isTrue);
        if (lateFailure) {
          client.pending.single.completeError(_httpError(500));
        } else {
          client.pending.single.complete(BytePayload(bytes: bytes));
        }
        // Drain real engine work even though there is no widget left to find.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        expect(saver.saved, isEmpty);
        _expectNoErrors(tester, errors, sink);
      },
    );
  }

  testWidgets(
    'changing URL clears ready content and saves only the new image',
    (tester) async {
      final bytes = (await tester.runAsync(_png))!;
      final client = _Client();
      final saver = _Saver();
      final sink = _Sink();
      final errors = _observeErrors(sink);
      await tester.pumpWidget(_app(client, saver));
      final l10n = _l10n(tester);
      client.pending.single.complete(BytePayload(bytes: bytes));
      await _waitFor(tester, find.byType(Image));

      await tester.pumpWidget(_app(client, saver, url: _secondUrl));
      expect(client.requests.map((request) => request.url), [
        _firstUrl.toString(),
        _secondUrl.toString(),
      ]);
      expect(find.byType(Image), findsNothing);
      expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
      expect(saver.saved, isEmpty);
      client.pending.last.complete(BytePayload(bytes: bytes));
      await _waitFor(tester, find.byType(Image));
      await tester.tap(find.byTooltip(l10n.reportDetailImageSave));
      await tester.pumpAndSettle();

      expect(saver.saved.single.name, 'second.png');
      expect(saver.saved.single.bytes, orderedEquals(bytes));
      _expectNoErrors(tester, errors, sink);
    },
  );

  testWidgets('a superseded pending URL cannot overwrite the current failure', (
    tester,
  ) async {
    final bytes = (await tester.runAsync(_png))!;
    final client = _Client();
    final saver = _Saver();
    final sink = _Sink();
    final errors = _observeErrors(sink);
    await tester.pumpWidget(_app(client, saver));
    final l10n = _l10n(tester);
    final firstToken = client.requests.single.token!;

    await tester.pumpWidget(_app(client, saver, url: _secondUrl));
    expect(firstToken.isCancelled, isTrue);
    client.pending.last.completeError(_httpError(404));
    await tester.pumpAndSettle();
    client.pending.first.complete(BytePayload(bytes: bytes));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text(_unavailable), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byTooltip(l10n.reportDetailImageSave), findsNothing);
    expect(saver.saved, isEmpty);
    _expectNoErrors(tester, errors, sink);
  });
}
