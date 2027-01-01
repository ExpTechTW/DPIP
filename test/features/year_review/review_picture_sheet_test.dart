/// Choosing which picture to share: what is offered, and that the one on
/// screen is the one that goes.
library;

import 'dart:convert';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:dpip/features/year_review/presentation/widgets/review_picture_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// A valid 1×1 PNG, followed by bytes that say what was asked for. Decoders
/// stop at IEND, so each picture is distinct and still an image.
Uint8List _png(String request) => Uint8List.fromList([
  ...base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==',
  ),
  ...utf8.encode(request),
]);

class _FakeRenderer implements ReviewPictureRenderer {
  final requests = <String>[];
  bool fail = false;

  @override
  Future<Result<Uint8List>> render(
    Uint8List input, {
    required ReviewPictureCard card,
    required ReviewPictureFormat format,
    required ReviewPictureTheme theme,
  }) async {
    final request = '${card.name} ${format.name} ${theme.name}';
    requests.add(request);
    if (fail) return const Err(UnexpectedFailure('no'));
    return Ok(_png(request));
  }

  @override
  Future<void> dispose() async {}
}

YearReview _review({bool moved = true}) => YearReview(
  year: 2026,
  usage: UsageSummary(
    opens: 12,
    activeDays: 3,
    foregroundMinutes: 40,
    busiestHour: 8,
    hours: List.filled(24, 1),
    screens: const [],
    recordingSince: DateTime.utc(2026),
    recorded: true,
  ),
  track: TrackSummary(
    totalKm: 12,
    distinctPlaces: 4,
    fixCount: 9,
    busiestMonth: 11,
    lastMonth: moved
        ? const MonthPath(
            month: 11,
            km: 12,
            segments: [
              [
                TrackPoint(latitude: 25.03, longitude: 121.5),
                TrackPoint(latitude: 25.05, longitude: 121.5),
              ],
            ],
          )
        : null,
  ),
);

void main() {
  late _FakeRenderer renderer;
  late List<String> shared;

  setUp(() {
    renderer = _FakeRenderer();
    shared = [];
  });

  Future<void> pump(
    WidgetTester tester, {
    YearReview? review,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: kHomeLocale,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: ReviewPictureSheet(
              review: review ?? _review(),
              renderer: renderer,
              share: (params) async {
                final bytes = await params.files!.single.readAsBytes();
                shared.add(utf8.decode(bytes.sublist(_png('').length)));
                return const ShareResult('ok', ShareResultStatus.success);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> share(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.share_rounded));
    await tester.pumpAndSettle();
  }

  testWidgets('shares the picture that was chosen', (tester) async {
    await pump(tester);
    await share(tester);
    expect(shared, ['summary story9By16 light']);

    await tester.tap(find.text('移動軌跡'));
    await tester.pumpAndSettle();
    await share(tester);
    expect(shared.last, 'track story9By16 light');

    await tester.drag(find.byType(PageView), const Offset(250, 0));
    await tester.pumpAndSettle();
    await share(tester);
    expect(shared.last, 'usage story9By16 light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('steps with the arrows, up to the last picture', (tester) async {
    double shown(IconData icon) => tester
        .widget<Opacity>(
          find.ancestor(of: find.byIcon(icon), matching: find.byType(Opacity)),
        )
        .opacity;
    const back = Icons.arrow_back_ios_new_rounded;
    const next = Icons.arrow_forward_ios_rounded;

    await pump(tester);
    expect((shown(back), shown(next)), (0, 1));

    await tester.tap(find.byIcon(next));
    await tester.pumpAndSettle();
    expect((shown(back), shown(next)), (1, 1));
    await share(tester);
    expect(shared, ['usage story9By16 light']);

    await tester.tap(find.byIcon(next));
    await tester.pumpAndSettle();
    expect((shown(back), shown(next)), (1, 0));

    await tester.tap(find.byIcon(back));
    await tester.pumpAndSettle();
    await share(tester);
    expect(shared.last, 'usage story9By16 light');
  });

  testWidgets('shares the chosen format and appearance', (tester) async {
    await pump(tester);
    await tester.tap(find.text('社群貼文'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pumpAndSettle();
    await share(tester);
    expect(shared, ['summary post4By5 dark']);
  });

  testWidgets('says what the movement picture gives away', (tester) async {
    double noteOpacity() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.textContaining('11 月走過的大致路線'),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    await pump(tester);
    expect(noteOpacity(), 0);
    await tester.tap(find.text('移動軌跡'));
    await tester.pumpAndSettle();
    expect(noteOpacity(), 1);
  });

  testWidgets('does not offer a picture there is no data for', (tester) async {
    await pump(tester, review: _review(moved: false));
    expect(find.text('總覽'), findsOneWidget);
    expect(find.text('使用時間'), findsOneWidget);
    expect(find.text('去過的地方'), findsNothing);
    expect(find.text('移動軌跡'), findsNothing);
  });

  testWidgets('a picture that failed can be retried, not shared', (
    tester,
  ) async {
    renderer.fail = true;
    await pump(tester);
    await share(tester);
    expect(shared, isEmpty);

    renderer.fail = false;
    await tester.tap(find.text('重試').first);
    await tester.pumpAndSettle();
    await share(tester);
    expect(shared, ['summary story9By16 light']);
  });

  for (final (name, size, scale) in [
    ('a small phone', const Size(320, 568), 1.0),
    ('landscape', const Size(844, 390), 1.0),
    ('large text', const Size(390, 844), 2.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      await pump(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }
}
