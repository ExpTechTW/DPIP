import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/presentation/widgets/cwa_isoseismal_entry.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _Client implements ApiClient {
  final urls = <String>[];

  @override
  Future<BytePayload> getBytesAbsolute(
    String url, {
    CancelToken? cancelToken,
  }) async {
    urls.add(url);
    return BytePayload(bytes: _png);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Saver implements ImageSaver {
  final names = <String>[];
  final images = <Uint8List>[];

  @override
  Future<Result<void>> ensurePermission() async => const Ok(null);

  @override
  Future<Result<void>> saveToGallery({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'image/png',
  }) async {
    names.add(fileName);
    images.add(bytes);
    return const Ok(null);
  }
}

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('localizes contour titles for $locale', (tester) async {
      await tester.pumpWidget(
        _app(_Client(), _Saver(), '115075-2026-1101-162007', locale: locale),
      );
      await _settleImages(tester);
      final context = tester.element(find.byType(CwaContourMaps));
      final l10n = AppLocalizations.of(context);
      expect(find.text(l10n.reportDetailIntensityMap), findsOneWidget);
      expect(find.text(l10n.reportDetailPgaMap), findsOneWidget);
      expect(find.text(l10n.reportDetailPgvMap), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('passes the image saver through all three contour sections', (
    tester,
  ) async {
    final client = _Client();
    final saver = _Saver();
    const reportId = '115075-2026-1101-162007';

    await tester.pumpWidget(_app(client, saver, reportId));
    await _settleImages(tester);

    for (var index = 0; index < 3; index++) {
      await tester.ensureVisible(find.byType(IconButton).at(index));
      await _settleImages(tester);
      await tester.tap(find.byType(IconButton).at(index));
      await _settleImages(tester);
    }

    expect(saver.names, [
      for (final suffix in ['i', 'a', 'v']) 'dpip-cwa-$suffix-$reportId.png',
    ]);
    expect(saver.images, everyElement(orderedEquals(_png)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reloads contour images when the report changes', (tester) async {
    final client = _Client();
    final saver = _Saver();
    const first = '115075-2026-1101-162007';
    const second = '115076-2026-1102-162007';

    await tester.pumpWidget(_app(client, saver, first));
    await _settleImages(tester);
    await tester.pumpWidget(_app(client, saver, second));
    await _settleImages(tester);

    expect(client.urls, [
      for (final id in [first, second])
        for (final suffix in ['i', 'a', 'v'])
          EarthquakeReport.contourImageUrl(id, suffix).toString(),
    ]);
    await tester.tap(find.byType(IconButton).first);
    await _settleImages(tester);
    expect(saver.names, ['dpip-cwa-i-$second.png']);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _settleImages(WidgetTester tester) async {
  // Predecoding uses the engine, which cannot finish on the fake test clock.
  // How long it takes depends on the machine, and the loading animation runs
  // until then, so real time passes until nothing moves any more.
  await tester.pump();
  for (var tries = 0; tries < 100; tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
    if (!tester.binding.hasScheduledFrame) return;
  }
  fail('the contour images are still loading');
}

Widget _app(
  ApiClient client,
  ImageSaver saver,
  String reportId, {
  Locale? locale,
}) {
  return Provider<ApiClient>.value(
    value: client,
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: CwaContourMaps(reportId: reportId, saver: saver),
        ),
      ),
    ),
  );
}
