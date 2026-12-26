import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/core/platform/image/instagram_stories.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report/earthquake_report_snapshot.dart';
import 'package:dpip/features/earthquake/domain/share/earthquake_share_input_v3.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_customization.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share/earthquake_share_format_bar.dart';
import 'package:dpip/features/earthquake/presentation/widgets/earthquake_share_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:dpip/shared/widgets/share/share_action_row.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

Future<Uint8List> _fixturePng(
  ui.Color color, [
  EqShareFormat format = EqShareFormat.information4By5,
]) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  final picture = recorder.endRecording();
  try {
    final image = picture.toImageSync(format.width, format.height);
    try {
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

class _Saver implements ImageSaver {
  Object? error;
  Uint8List? saved;

  @override
  Future<Result<void>> saveToGallery({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'image/png',
  }) async {
    if (error case final error?) throw error;
    saved = bytes;
    return const Ok(null);
  }

  @override
  Future<Result<void>> ensurePermission() async => const Ok(null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const mobile = {TargetPlatform.android, TargetPlatform.iOS};
  const flavor = String.fromEnvironment('FLUTTER_APP_FLAVOR');
  testWidgets('Stories follows the mobile production flavor ($appFlavor)', (
    tester,
  ) async {
    expect(appFlavor, flavor.isEmpty ? null : flavor);
    expect(InstagramStories.isEnabled, flavor == 'production');
  }, variant: const TargetPlatformVariant(mobile));
  final source = CoreEarthquakeReportSnapshot.decode(
    File(
      'test/features/earthquake/domain/fixtures/share_input/exptech-modern.json',
    ).readAsBytesSync(),
    requestedReportId: '115000-2026-0422-111524',
  );
  final historical = CoreEarthquakeReportSnapshot.decode(
    File(
      'test/features/earthquake/domain/fixtures/share_input/exptech-historical.json',
    ).readAsBytesSync(),
    requestedReportId: '105006-2016-0206-035726',
  );
  final input = adaptEarthquakeShareSnapshotV3(source);
  final trusted = Ok(source);
  final l10n = lookupAppLocalizations(kHomeLocale);
  final retry = find.text(l10n.commonRetry);
  final save = find.widgetWithIcon(IconButton, Icons.download_rounded);
  final copyButton = find.widgetWithIcon(
    IconButton,
    Icons.content_copy_rounded,
  );
  final primary = find.widgetWithText(FilledButton, l10n.reportShareSend);
  final shareButton = find.text(l10n.reportShareSend);
  late Uint8List lightPng;
  late Uint8List darkPng;
  late Uint8List lightStory;
  late Uint8List darkStory;
  late Uint8List wide;

  setUpAll(() async {
    wide = await _fixturePng(
      const ui.Color(0xff112233),
      EqShareFormat.landscape16By9,
    );
    lightPng = await _fixturePng(const ui.Color(0xFFFFFFFF));
    darkPng = await _fixturePng(const ui.Color(0xFF000000));
    lightStory = await _fixturePng(
      const ui.Color(0xFF445566),
      EqShareFormat.story9By16,
    );
    darkStory = await _fixturePng(
      const ui.Color(0xFF17263A),
      EqShareFormat.story9By16,
    );
  });

  Widget dialog({
    Result<CoreEarthquakeReportSnapshot>? evidence,
    Future<Result<ReportPicture>> Function()? open,
    EarthquakeReport? report,
    ImageSaver? saver,
    Future<ShareResult> Function(ShareParams)? share,
    Locale locale = kHomeLocale,
    Duration timeout = const Duration(seconds: 20),
    ThemeData? theme,
    ThemeData? darkTheme,
    ThemeMode? themeMode,
    bool modal = false,
    bool Function()? isCurrent,
  }) {
    final sheet = EarthquakeShareSheet(
      report: report ?? source.report,
      source: evidence ?? trusted,
      openRenderer: open ?? () async => throw StateError('Unexpected open'),
      saver: saver ?? _Saver(),
      isReportCurrent: isCurrent ?? () => true,
      share: share,
      renderTimeout: timeout,
    );
    return MaterialApp(
      theme: theme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(
        body: modal
            ? Builder(
                builder: (context) => TextButton(
                  onPressed: () => sheet.show(context),
                  child: const Text('Open share sheet'),
                ),
              )
            : sheet,
      ),
    );
  }

  Finder setting(String label) => find.ancestor(
    of: find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == label,
    ),
    matching: find.byType(FilledButton),
  );

  final stories = find.widgetWithText(
    MenuItemButton,
    l10n.reportShareInstagram,
  );
  final other = find.widgetWithText(
    MenuItemButton,
    l10n.reportShareOtherMethods,
  );
  final toolbar = find.byType(EarthquakeShareFormatBar);
  Finder formatButton(String ratio) => find.widgetWithText(FilledButton, ratio);
  final mapControl = setting(l10n.reportShareMapMode);
  final appearanceControl = setting(l10n.reportShareTheme);

  Finder choice(String value) => find.widgetWithText(MenuItemButton, value);

  Finder menuSurface(Finder option) => find
      .ancestor(
        of: option,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.type == MaterialType.canvas,
        ),
      )
      .first;

  Future<void> tapVisible(WidgetTester tester, Finder target) async {
    expect(target, findsOneWidget);
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  Future<void> selectMethod(WidgetTester tester, Finder method) async {
    await tapVisible(tester, primary);
    expect(stories, findsOneWidget);
    expect(other, findsOneWidget);
    await tapVisible(tester, method);
    await tester.pump();
    expect(find.byType(MenuItemButton), findsNothing);
    await tester.pump();
  }

  Future<void> selectFormat(WidgetTester tester, String ratio) =>
      tapVisible(tester, formatButton(ratio));

  Future<void> choose(WidgetTester tester, Finder control, String value) async {
    await tapVisible(tester, control);
    await tapVisible(tester, choice(value));
    await tester.pump();
  }

  ui.Image preview(WidgetTester tester) =>
      tester.widget<RawImage>(find.byType(RawImage)).image!;

  Future<int> previewPixel(WidgetTester tester) async {
    final image = preview(tester);
    final pixel = await tester.runAsync(image.toByteData);
    return pixel!.getUint32(0);
  }

  bool canAct(WidgetTester tester, Finder label) {
    return label.evaluate().isNotEmpty &&
        tester
            .getSemantics(label)
            .getSemanticsData()
            .hasAction(ui.SemanticsAction.tap);
  }

  bool canSave(WidgetTester tester) => canAct(tester, save);

  Future<void> waitForImage(WidgetTester tester) async {
    // The engine decodes asynchronously outside the fake clock.
    for (var i = 0; i < 100; i++) {
      await tester.pump();
      if (canSave(tester)) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(canSave(tester), isTrue);
  }

  final viewport = find.descendant(
    of: find.byType(EarthquakeShareSheet),
    matching: find.byType(Scaffold),
  );
  final actions = [copyButton, primary, save];
  const ratios = ['9:16', '4:5', '16:9'];
  List<Rect> geometry(WidgetTester tester) => [
    for (final finder in [
      find.byType(EarthquakeShareSheet),
      find.text(l10n.reportShareTitle),
      find
          .ancestor(
            of: find.text(l10n.reportShareTitle),
            matching: find.byType(Row),
          )
          .first,
      toolbar,
      for (final ratio in ratios) formatButton(ratio),
      viewport,
      appearanceControl,
      mapControl,
      ...actions,
    ])
      tester.getRect(finder),
  ];

  Future<void> openModal(
    WidgetTester tester,
    Size size,
    double scale,
    Brightness brightness, {
    Future<ShareResult> Function(ShareParams)? share,
    ImageSaver? saver,
    bool Function()? isCurrent,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      dialog(
        modal: true,
        theme: AppTheme.of(brightness),
        share: share,
        saver: saver,
        isCurrent: isCurrent,
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, format) async => switch (format) {
              EqShareFormat.story9By16 => lightStory,
              EqShareFormat.information4By5 => lightPng,
              EqShareFormat.landscape16By9 => wide,
            },
            () {},
            supportsProductionStory9By16: true,
          ),
        ),
      ),
    );
    await tapVisible(tester, find.text('Open share sheet'));
    await tester.pump(const Duration(milliseconds: 400));
    await waitForImage(tester);
  }

  for (final size in const [
    Size(320, 640),
    Size(360, 740),
    Size(390, 844),
    Size(430, 932),
    Size(360, 480),
    Size(844, 390),
  ]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('stable formats $size at $scale in ${brightness.name}', (
          tester,
        ) async {
          await openModal(tester, size, scale, brightness);
          final initial = geometry(tester);
          for (final type in [Icon, AspectRatio]) {
            expect(
              find.descendant(of: toolbar, matching: find.byType(type)),
              findsNothing,
            );
          }
          // Visit every directed edge once, including cache hits.
          for (final ratio in ['4:5', '16:9', '9:16', '16:9', '4:5', '9:16']) {
            final target = formatButton(ratio);
            expect(target.hitTestable(), findsOneWidget);
            await tester.tap(target);
            await tester.pump();
            expect(geometry(tester), initial);
            expect(actions.every((a) => !canAct(tester, a)), isTrue);
            await waitForImage(tester);
            expect(geometry(tester), initial);
            final frame = tester.getRect(viewport);
            final image = tester.getRect(find.byType(RawImage));
            expect(image.center.dx, closeTo(frame.center.dx, 0.001));
            expect(image.center.dy, closeTo(frame.center.dy, 0.001));
            expect(image.width, lessThanOrEqualTo(frame.width + 0.001));
            expect(image.height, lessThanOrEqualTo(frame.height + 0.001));
            expect(
              image.size.aspectRatio,
              closeTo(switch (ratio) {
                '9:16' => 9 / 16,
                '4:5' => 4 / 5,
                _ => 16 / 9,
              }, 0.001),
            );
            expect(
              tester.widget<RawImage>(find.byType(RawImage)).fit,
              BoxFit.contain,
            );
          }

          for (final ratio in ratios) {
            final node = tester.getSemantics(formatButton(ratio));
            expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
            expect(
              node.flagsCollection.isSelected,
              ratio == '9:16' ? ui.Tristate.isTrue : ui.Tristate.isFalse,
            );
            expect(node.value, ratio);
            expect(
              node.rect.width,
              greaterThanOrEqualTo(kMinInteractiveDimension),
            );
            expect(
              node.rect.height,
              greaterThanOrEqualTo(kMinInteractiveDimension),
            );
          }
          for (final text in find.byType(Text).evaluate()) {
            expect(
              (text.findRenderObject()! as RenderParagraph).didExceedMaxLines,
              isFalse,
            );
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
    'loading, failure, retry, theme and map changes keep the same viewport',
    (tester) async {
      final first = Completer<Uint8List>();
      final second = Completer<Uint8List>();
      var renders = 0;
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, _, theme, _) async => switch (++renders) {
                1 => first.future,
                2 => second.future,
                _ => theme == EqTheme.light ? lightStory : darkStory,
              },
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      await tester.pump();
      final initial = geometry(tester);
      first.complete(Uint8List(0));
      await tester.pumpAndSettle();
      expect(retry.hitTestable(), findsOneWidget);
      expect(geometry(tester), initial);
      await tester.tap(retry);
      await tester.pump();
      expect(canSave(tester), isFalse);
      expect(geometry(tester), initial);
      second.complete(lightStory);
      await waitForImage(tester);
      expect(geometry(tester), initial);
      for (final (control, label) in [
        (appearanceControl, l10n.themeDark),
        (mapControl, l10n.reportShareTowns),
      ]) {
        await choose(tester, control, label);
        expect(geometry(tester), initial);
        await waitForImage(tester);
        expect(geometry(tester), initial);
      }
      expect(renders, 4);
    },
  );

  for (final (size, scale) in const [
    (Size(390, 844), 1.0),
    (Size(320, 568), 2.0),
    (Size(844, 390), 2.0),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'share overlay keeps all bounds at $size, $scale, ${brightness.name}',
        (tester) async {
          final saver = _Saver();
          const clipboard = MethodChannel('com.exptech.dpip/image_saver');
          final messenger = tester.binding.defaultBinaryMessenger;
          var copies = 0;
          messenger.setMockMethodCallHandler(clipboard, (call) async {
            copies++;
            return true;
          });
          addTearDown(
            () => messenger.setMockMethodCallHandler(clipboard, null),
          );
          final shared = <ShareParams>[];
          await openModal(
            tester,
            size,
            scale,
            brightness,
            saver: saver,
            share: (params) async {
              expect(find.byType(MenuItemButton), findsNothing);
              shared.add(params);
              return const ShareResult('', ShareResultStatus.dismissed);
            },
          );
          for (final ratio in ['9:16', '4:5']) {
            if (ratio != '9:16') {
              await selectFormat(tester, ratio);
              await waitForImage(tester);
            }
            await tester.ensureVisible(primary);
            await tester.pumpAndSettle();
            final image = preview(tester);
            List<Rect> bounds() => [
              tester.getRect(find.byType(BottomSheet)),
              ...geometry(tester),
              tester.getRect(find.byType(RawImage)),
            ];
            final before = bounds();
            for (final target in [primary, copyButton, save, null]) {
              await tester.tap(primary);
              await tester.pump();
              expect(bounds(), before);
              await tester.pumpAndSettle();
              expect(bounds(), before);
              expect(
                tester.getSemantics(primary).flagsCollection.isExpanded,
                ui.Tristate.isTrue,
              );
              for (final method in [stories, other]) {
                expect(method.hitTestable(), findsOneWidget);
                expect(tester.getSize(method).height, greaterThanOrEqualTo(48));
              }
              expect(
                tester.getBottomLeft(menuSurface(other)).dy,
                lessThan(tester.getTopLeft(primary).dy),
              );
              if (target == null) {
                await tester.binding.handlePopRoute();
              } else {
                await tester.tap(target);
              }
              await tester.pumpAndSettle();
              expect(find.byType(MenuItemButton), findsNothing);
              expect(bounds(), before);
              expect(preview(tester), same(image));
              expect(
                tester.getSemantics(primary).flagsCollection.isExpanded,
                ui.Tristate.isFalse,
              );
              expect(saver.saved, isNull);
              expect(copies, 0);
              expect(shared, isEmpty);
              expect(find.byType(SnackBar), findsNothing);
            }
          }
          await selectFormat(tester, '16:9');
          await waitForImage(tester);
          await tapVisible(tester, primary);
          await tester.pumpAndSettle();
          expect(find.byType(MenuItemButton), findsNothing);
          expect(shared.single.sharePositionOrigin, tester.getRect(primary));
          expect(await shared.single.files!.single.readAsBytes(), wide);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(EarthquakeShareSheet), findsNothing);
        },
      );
    }
  }

  testWidgets(
    'closing the parent or a replaced opening rejects old menu callbacks',
    (tester) async {
      final calls = <String>[];
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return true;
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openModal(
        tester,
        const Size(390, 844),
        1,
        Brightness.light,
        share: (_) async {
          calls.add('shared');
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      );
      await tapVisible(tester, primary);
      final stale = tester.widget<MenuItemButton>(stories).onPressed!;
      await tester.tap(formatButton('16:9'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(
        tester.getSemantics(formatButton('9:16')).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      await tapVisible(tester, primary);
      stale();
      await tester.pumpAndSettle();
      expect(stories, findsOneWidget);
      await tester.tapAt(const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(find.byType(EarthquakeShareSheet), findsOneWidget);
      await tapVisible(tester, primary);
      final oldShare = tester.widget<MenuItemButton>(other).onPressed!;
      Navigator.of(tester.element(primary)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(EarthquakeShareSheet), findsNothing);
      expect(find.byType(MenuItemButton), findsNothing);
      oldShare();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    },
  );

  testWidgets(
    'late unavailability cancels an in-progress tap and leaves direct sharing',
    (tester) async {
      final pending = Completer<bool>();
      final calls = <String>[];
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return pending.future;
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openModal(
        tester,
        const Size(390, 844),
        1,
        Brightness.light,
        share: (params) async {
          expect(await params.files!.single.readAsBytes(), lightStory);
          calls.add('shared');
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      );
      final before = geometry(tester);
      await tapVisible(tester, primary);
      final stale = tester.widget<MenuItemButton>(other).onPressed!;
      final press = await tester.startGesture(tester.getCenter(stories));
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      await press.up();
      stale();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(geometry(tester), before);
      await tapVisible(tester, primary);
      await tester.pumpAndSettle();
      expect(calls, ['shared']);
      expect(geometry(tester), before);
    },
  );

  testWidgets('method handoff rechecks report and lifecycle after closing', (
    tester,
  ) async {
    var current = true;
    final calls = <String>[];
    const channel = MethodChannel('com.exptech.dpip/instagram_stories');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isAvailable') return true;
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openModal(
      tester,
      const Size(390, 844),
      1,
      Brightness.light,
      isCurrent: () => current,
      share: (_) async {
        calls.add('shared');
        return const ShareResult('', ShareResultStatus.dismissed);
      },
    );
    await tapVisible(tester, primary);
    await tester.tap(stories);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(stories, findsNothing);
    expect(calls, isEmpty);
    await tapVisible(tester, primary);
    await tester.tap(other);
    await tester.pump();
    current = false;
    await tester.pumpAndSettle();
    expect(other, findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('iPad rejects invalid popovers and anchors the next share once', (
    tester,
  ) async {
    final origins = <Rect?>[];
    await openModal(
      tester,
      const Size(1024, 1366),
      1,
      Brightness.light,
      share: (params) async {
        origins.add(params.sharePositionOrigin);
        return const ShareResult('', ShareResultStatus.dismissed);
      },
    );
    await selectFormat(tester, '16:9');
    await waitForImage(tester);
    final send = tester
        .widget<ShareActionRow>(find.byType(ShareActionRow))
        .onAction!;
    for (final rect in [
      null,
      Rect.zero,
      const Rect.fromLTWH(0, 0, double.infinity, 20),
      const Rect.fromLTWH(double.nan, 0, 20, 20),
    ]) {
      send(ShareAction.share, () => rect);
      await tester.pumpAndSettle();
      expect(origins, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      expect(canAct(tester, primary), isTrue);
    }
    send(ShareAction.share, null);
    await tester.pumpAndSettle();
    expect(origins, isEmpty);
    tester.view.physicalSize = const Size(1366, 1024);
    await tester.pumpAndSettle();
    final expected = tester.getRect(primary);
    await tester.tap(primary);
    await tester.tap(primary);
    await tester.pumpAndSettle();
    expect(origins, [expected]);
    expect(find.byType(SnackBar), findsNothing);
  }, variant: TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('a double selection hands off one PNG after dismissal', (
    tester,
  ) async {
    final reply = Completer<ShareResult>();
    final calls = <String>[];
    const channel = MethodChannel('com.exptech.dpip/instagram_stories');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isAvailable') return true;
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openModal(
      tester,
      const Size(390, 844),
      1,
      Brightness.light,
      share: (params) async {
        expect(find.byType(MenuItemButton), findsNothing);
        expect(params.sharePositionOrigin, tester.getRect(primary));
        calls.add('shared');
        return reply.future;
      },
    );
    final initial = geometry(tester);
    await tapVisible(tester, primary);
    final stale = tester.widget<MenuItemButton>(stories).onPressed!;
    await tester.tap(other);
    await tester.tap(other);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(calls, ['shared']);
    expect(actions.every((a) => !canAct(tester, a)), isTrue);
    expect(geometry(tester), initial);
    stale();
    reply.complete(const ShareResult('', ShareResultStatus.dismissed));
    await tester.pumpAndSettle();
    stale();
    await tester.pumpAndSettle();
    expect(calls, ['shared']);
    expect(geometry(tester), initial);
  });

  testWidgets(
    'rotating with an open menu allows a fresh selection without exporting',
    (tester) async {
      var shared = 0;
      await openModal(
        tester,
        const Size(390, 844),
        2,
        Brightness.dark,
        share: (_) async {
          shared++;
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      );
      await tapVisible(tester, primary);
      expect(stories, findsOneWidget);
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(shared, 0);
      await selectMethod(tester, other);
      expect(shared, 1);
    },
  );

  testWidgets(
    'keyboard and reduced motion restore Share focus after dismissal',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(
            reduceMotion: true,
            accessibleNavigation: true,
          );
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var shared = 0;
      await openModal(
        tester,
        const Size(390, 844),
        1,
        Brightness.light,
        share: (_) async {
          expect(find.byType(MenuItemButton), findsNothing);
          shared++;
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      );
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      void focused(Finder child) {
        expect(
          Focus.of(tester.element(child)).hasFocus,
          isTrue,
          reason: '$child',
        );
      }

      for (final target in [
        find.byIcon(Icons.close_rounded),
        for (final ratio in ratios) find.text(ratio),
        find.text(l10n.reportShareFollowApp),
        find.text(l10n.reportShareStations),
        find.byIcon(Icons.content_copy_rounded),
        shareButton,
        find.byIcon(Icons.download_rounded),
      ]) {
        await key(LogicalKeyboardKey.tab);
        focused(target);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await key(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      focused(shareButton);
      for (final dismiss in [true, false]) {
        await key(LogicalKeyboardKey.enter);
        focused(find.text(l10n.reportShareInstagram));
        expect(
          tester.getSemantics(stories).getSemanticsData().label,
          l10n.reportShareInstagramAccessibility,
        );
        await key(LogicalKeyboardKey.arrowDown);
        focused(find.text(l10n.reportShareOtherMethods));
        await key(
          dismiss ? LogicalKeyboardKey.escape : LogicalKeyboardKey.enter,
        );
        expect(find.byType(MenuItemButton), findsNothing);
        expect(shared, dismiss ? 0 : 1);
        if (dismiss) focused(shareButton);
      }
    },
  );

  testWidgets('format options fit the label and ratio without an icon slot', (
    tester,
  ) async {
    await openModal(tester, const Size(390, 844), 1, Brightness.light);
    for (final (ratio, label) in [
      ('9:16', l10n.reportShareStoryFormat),
      ('4:5', l10n.reportSharePostFormat),
      ('16:9', l10n.reportShareLandscapeFormat),
    ]) {
      final button = formatButton(ratio);
      expect(tester.getSemantics(button).label, label);
      final bounds = tester.getRect(button);
      final name = tester.getRect(find.text(label));
      final value = tester.getRect(find.text(ratio));
      expect(name.bottom, lessThanOrEqualTo(value.top));
      expect(name.top - bounds.top, closeTo(bounds.bottom - value.bottom, 1));
      expect(bounds.height, inInclusiveRange(kMinInteractiveDimension, 56));
    }
  });

  testWidgets('modal controls have a hit-testable 48 dp target', (
    tester,
  ) async {
    await openModal(tester, const Size(390, 844), 1, Brightness.light);
    for (final target in [
      find.widgetWithIcon(IconButton, Icons.close_rounded),
      for (final ratio in ratios) formatButton(ratio),
      appearanceControl,
      mapControl,
      ...actions,
    ]) {
      final size = tester.getSize(target);
      expect(
        size.shortestSide,
        greaterThanOrEqualTo(kMinInteractiveDimension),
        reason: '$target',
      );
      // Sample just inside the four corners, including the padded area
      // outside the visible 38 dp settings pills.
      for (final x in [-1, 1]) {
        for (final y in [-1, 1]) {
          final at = Alignment(x * 47.9 / size.width, y * 47.9 / size.height);
          expect(target.hitTestable(at: at), findsOneWidget);
        }
      }
    }
  }, variant: const TargetPlatformVariant(mobile));

  for (final brightness in Brightness.values) {
    testWidgets(
      'format selection survives a disabled export in ${brightness.name}',
      (tester) async {
        final reply = Completer<ShareResult>();
        final theme = AppTheme.of(brightness, contrast: ContrastStep.high);
        final colors = theme.colorScheme;
        await tester.pumpWidget(
          dialog(
            theme: theme,
            open: () async => Ok(
              ReportPicture.forTesting(
                (_, _, _, format) async =>
                    format == EqShareFormat.story9By16 ? lightStory : lightPng,
                () {},
                supportsProductionStory9By16: true,
              ),
            ),
            share: (_) => reply.future,
          ),
        );
        await waitForImage(tester);
        await selectFormat(tester, '4:5');
        await waitForImage(tester);
        void check({required bool enabled}) {
          for (final ratio in ratios) {
            final option = formatButton(ratio);
            final node = tester.getSemantics(option);
            final selected = ratio == '4:5';
            expect(
              node.flagsCollection.isSelected,
              selected ? ui.Tristate.isTrue : ui.Tristate.isFalse,
            );
            expect(
              node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
              enabled,
            );
            final ink = enabled
                ? selected
                      ? colors.onPrimary
                      : colors.onSurfaceVariant
                : colors.onSurface.withValues(alpha: 0.38);
            for (final text in [node.label, ratio]) {
              expect(
                tester
                    .renderObject<RenderParagraph>(
                      find.descendant(of: option, matching: find.text(text)),
                    )
                    .text
                    .style!
                    .color,
                ink,
              );
            }
            final surface = tester.widget<Material>(
              find.descendant(of: option, matching: find.byType(Material)),
            );
            final active = selected
                ? colors.primary
                : colors.surfaceContainerHighest;
            final disabled = selected
                ? colors.surfaceContainerHighest
                : colors.surfaceContainer;
            expect(surface.color, enabled ? active : disabled);
            expect(surface.shape is StadiumBorder, selected);
          }
        }

        check(enabled: true);
        await selectMethod(tester, other);
        check(enabled: false);
        await tapVisible(tester, formatButton('9:16'));
        check(enabled: false);
        reply.complete(const ShareResult('', ShareResultStatus.dismissed));
        await tester.pumpAndSettle();
        check(enabled: true);
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets('format and feedback contrast in ${brightness.name}', (
      tester,
    ) async {
      await openModal(tester, const Size(390, 844), 1, brightness);
      final scheme = AppTheme.of(brightness).colorScheme;
      void contrast(Color ink, Color background, {double min = 4.5}) {
        final light = ink.computeLuminance() + 0.05;
        final dark = background.computeLuminance() + 0.05;
        expect(
          light > dark ? light / dark : dark / light,
          greaterThanOrEqualTo(min),
        );
      }

      Color ink(Finder text) =>
          tester.renderObject<RenderParagraph>(text).text.style!.color!;
      for (final ratio in ['9:16', '16:9']) {
        await tester.tap(formatButton(ratio));
        await tester.pump();
        for (final r in ratios) {
          final color = ink(find.text(r));
          expect(
            color,
            r == ratio ? scheme.onPrimary : scheme.onSurfaceVariant,
          );
          contrast(
            color,
            r == ratio ? scheme.primary : scheme.surfaceContainerHighest,
          );
        }
        await waitForImage(tester);
      }
      contrast(ink(shareButton), scheme.primary);
      contrast(
        ink(find.text(l10n.reportShareFollowApp)),
        scheme.surfaceContainerHighest,
      );
      contrast(scheme.onSurfaceVariant, scheme.surfaceContainerHighest, min: 3);
      contrast(scheme.onPrimary, scheme.primary, min: 3);
      await selectFormat(tester, '9:16');
      await waitForImage(tester);
      await tapVisible(tester, primary);
      final surface = tester.widget<Material>(menuSurface(stories));
      contrast(ink(find.text(l10n.reportShareInstagram)), surface.color!);
      contrast(ink(find.text(l10n.reportShareOtherMethods)), surface.color!);
    });
  }

  testWidgets(
    'all app locales support large toolbar labels without enabling new renderer locales',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final locale in appSupportedLocales) {
        if (locale == kHomeLocale) continue;
        await tester.pumpWidget(dialog(locale: locale));
        await tester.pumpAndSettle();
        final strings = lookupAppLocalizations(locale);
        expect(
          find.text(strings.reportShareUnsupportedLanguage),
          findsOneWidget,
        );
        for (final name in [
          strings.reportShareStoryFormat,
          strings.reportSharePostFormat,
          strings.reportShareLandscapeFormat,
        ]) {
          final label = find.descendant(of: toolbar, matching: find.text(name));
          await tester.ensureVisible(label);
          await tester.pump();
          expect(label.hitTestable(), findsOneWidget);
        }
        for (final text in find.byType(Text).evaluate()) {
          expect(
            (text.findRenderObject()! as RenderParagraph).didExceedMaxLines,
            isFalse,
          );
        }
        expect(actions.every((a) => !canAct(tester, a)), isTrue);
        expect(tester.takeException(), isNull, reason: locale.toString());
      }
    },
  );

  testWidgets('stale actions cannot export a pending or wrong-size PNG', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    final saver = _Saver();
    final calls = <String>[];
    for (final channel in const [
      MethodChannel('com.exptech.dpip/instagram_stories'),
      MethodChannel('com.exptech.dpip/image_saver'),
    ]) {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    await tester.pumpWidget(
      dialog(
        saver: saver,
        share: (_) async {
          calls.add('system');
          return const ShareResult('', ShareResultStatus.success);
        },
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, format) async => format == EqShareFormat.story9By16
                ? lightStory
                : pending.future,
            () {},
            supportsProductionStory9By16: true,
          ),
        ),
      ),
    );
    await waitForImage(tester);
    final previous = tester
        .widget<ShareActionRow>(find.byType(ShareActionRow))
        .onAction!;
    await selectFormat(tester, '4:5');
    void tryStaleActions() {
      for (final action in ShareAction.values) {
        previous(action, () => tester.getRect(primary));
      }
      expect(actions.every((a) => !canAct(tester, a)), isTrue);
    }

    tryStaleActions();
    pending.complete(lightStory);
    for (var i = 0; i < 100 && retry.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(retry, findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    tryStaleActions();
    await tester.pumpAndSettle();
    expect(calls, ['isAvailable', 'isAvailable']);
    expect(saver.saved, isNull);
  });

  testWidgets(
    'gallery settings recovery stays reachable and clears with the selection',
    (tester) async {
      const channel = MethodChannel('qa/earthquake-gallery');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async => 'denied');
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        dialog(
          saver: IosImageSaver(channel: channel, isSupportedPlatform: true),
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, _, _, format) async =>
                  format == EqShareFormat.story9By16 ? lightStory : lightPng,
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      await waitForImage(tester);
      final initial = geometry(tester);
      await tapVisible(tester, save);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      expect(
        find.text(l10n.permissionOpenSettings).hitTestable(),
        findsOneWidget,
      );
      expect(geometry(tester), initial);
      await selectFormat(tester, '4:5');
      await waitForImage(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(geometry(tester), initial);
    },
  );

  testWidgets(
    'Instagram uses the selected, validated PNG',
    (tester) async {
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      final stickerReply = Completer<bool>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return true;
        if (call.method == 'preparePng') {
          calls.add(call);
          return 'prepared-${calls.length}';
        }
        expect(call.method, 'sharePng');
        expect(call.arguments, 'prepared-${calls.length}');
        if (calls.length == 1) return stickerReply.future;
        if (calls.length == 2) {
          throw PlatformException(code: 'instagram_unavailable');
        }
        if (calls.length == 3) {
          throw PlatformException(code: 'launch_failed');
        }
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final pendingStory = Completer<Uint8List>();
      final landscape = (await tester.runAsync(
        () => _fixturePng(
          const ui.Color(0xff778899),
          EqShareFormat.landscape16By9,
        ),
      ))!;
      final renders = <EqShareFormat>[];
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, _, theme, format) async {
                renders.add(format);
                return switch (format) {
                  EqShareFormat.information4By5 =>
                    theme == EqTheme.dark ? darkPng : lightPng,
                  EqShareFormat.story9By16 => pendingStory.future,
                  EqShareFormat.landscape16By9 => landscape,
                };
              },
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      final instagram = stories;
      expect(canSave(tester), isFalse);
      expect(canAct(tester, instagram), isFalse);
      expect(renders, [EqShareFormat.story9By16]);
      expect(calls, isEmpty);
      pendingStory.complete(lightStory);
      await waitForImage(tester);
      await selectMethod(tester, instagram);
      expect(calls.single.method, 'preparePng');
      expect(calls.single.arguments, {
        'mode': 'background',
        'png': lightStory,
        'dark': false,
      });
      expect(canSave(tester), isFalse);
      expect(canAct(tester, instagram), isFalse);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(CircularProgressIndicator),
          matching: find.byType(ShareActionRow),
        ),
        findsOneWidget,
      );
      stickerReply.complete(true);
      await tester.pump();
      expect(canSave(tester), isTrue);
      expect(find.text(l10n.reportShareInstagramOpened), findsOneWidget);

      await selectFormat(tester, '4:5');
      await waitForImage(tester);
      await selectMethod(tester, instagram);
      expect(calls[1].arguments, {
        'mode': 'sticker',
        'png': lightPng,
        'dark': false,
      });
      expect(find.text(l10n.reportShareInstagramUnavailable), findsOneWidget);
      expect(canAct(tester, instagram), isFalse);
      expect(canSave(tester), isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await selectMethod(tester, instagram);
      expect(find.text(l10n.reportShareInstagramLaunchFailed), findsOneWidget);
      expect(canSave(tester), isTrue);
      await selectFormat(tester, '16:9');
      await waitForImage(tester);
      expect(
        tester.getSemantics(primary).flagsCollection.isExpanded,
        ui.Tristate.none,
      );
      expect(calls, hasLength(3));

      await selectFormat(tester, '4:5');
      await waitForImage(tester);
      await selectMethod(tester, instagram);
      expect(calls.last.arguments, calls[1].arguments);
      expect(renders, [
        EqShareFormat.story9By16,
        EqShareFormat.information4By5,
        EqShareFormat.landscape16By9,
      ]);
      await choose(tester, appearanceControl, l10n.themeDark);
      await waitForImage(tester);
      await selectMethod(tester, instagram);
      expect(calls.last.arguments, {
        'mode': 'sticker',
        'png': darkPng,
        'dark': true,
      });
    },
    variant: TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'dismissal during Stories preparation discards the staged image',
    (tester) async {
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      final staged = Completer<String>();
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return true;
        calls.add(call);
        return call.method == 'preparePng' ? staged.future : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting((_, _, _, _) async => lightPng, () {}),
          ),
        ),
      );
      await waitForImage(tester);
      await selectMethod(tester, stories);
      await tester.pumpWidget(const SizedBox.shrink());
      staged.complete('staged-image');
      await tester.pumpAndSettle();
      expect(calls.map((call) => call.method), ['preparePng', 'discardPng']);
      expect(calls.last.arguments, 'staged-image');
    },
    variant: TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'backgrounding during Stories preparation cancels even after resume',
    (tester) async {
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      final staged = Completer<String>();
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return true;
        calls.add(call);
        return call.method == 'preparePng' ? staged.future : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting((_, _, _, _) async => lightPng, () {}),
          ),
        ),
      );
      await waitForImage(tester);
      await selectMethod(tester, stories);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      staged.complete('staged-image');
      await tester.pumpAndSettle();
      expect(calls.map((call) => call.method), ['preparePng', 'discardPng']);
      expect(calls.last.arguments, 'staged-image');
    },
    variant: TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'availability refresh ignores older replies and allows an unknown handoff',
    (tester) async {
      const channel = MethodChannel('com.exptech.dpip/instagram_stories');
      final messenger = tester.binding.defaultBinaryMessenger;
      final firstQuery = Completer<bool>();
      final handoff = Completer<bool>();
      final queriedModes = <Object?>[];
      var stickerQueries = 0;
      var launches = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') {
          queriedModes.add(call.arguments);
          if (call.arguments == 'background') return true;
          return switch (++stickerQueries) {
            1 => firstQuery.future,
            2 => false,
            _ => null,
          };
        }
        if (call.method == 'preparePng') return 'prepared';
        expect(call.method, 'sharePng');
        expect(call.arguments, 'prepared');
        launches++;
        return handoff.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting((_, _, _, _) async => lightPng, () {}),
          ),
        ),
      );
      await waitForImage(tester);
      final initial = tester.getRect(primary);
      expect(
        tester.getSemantics(primary).flagsCollection.isExpanded,
        ui.Tristate.isFalse,
      );

      Future<void> resume() async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
      }

      await resume();
      expect(stickerQueries, 2);
      expect(canSave(tester), isTrue);
      expect(
        tester.getSemantics(primary).flagsCollection.isExpanded,
        ui.Tristate.none,
      );
      expect(tester.getRect(primary), initial);
      firstQuery.complete(true);
      await tester.pump();
      expect(
        tester.getSemantics(primary).flagsCollection.isExpanded,
        ui.Tristate.none,
      );
      expect(launches, 0);

      await resume();
      await tester.pumpAndSettle();
      expect(queriedModes, [
        'sticker',
        'background',
        'sticker',
        'background',
        'sticker',
        'background',
      ]);
      expect(tester.getRect(primary), initial);
      expect(find.text(l10n.reportShareInstagramUnavailable), findsNothing);
      await selectMethod(tester, stories);
      expect(launches, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      handoff.complete(true);
      await tester.pump();
      expect(find.text(l10n.reportShareInstagramOpened), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'system sharing alone shows progress while utilities are locked',
    (tester) async {
      final reply = Completer<ShareResult>();
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting((_, _, _, _) async => lightPng, () {}),
          ),
          share: (_) => reply.future,
        ),
      );
      await waitForImage(tester);
      await selectMethod(tester, other);
      await tester.pump();
      expect(
        find.descendant(
          of: primary,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(tester.getSemantics(primary).value, l10n.reportShareExporting);
      expect(canAct(tester, stories), isFalse);
      expect(canAct(tester, copyButton), isFalse);
      expect(canSave(tester), isFalse);
      reply.complete(const ShareResult('', ShareResultStatus.dismissed));
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(canSave(tester), isTrue);
    },
  );

  testWidgets('keeps the three existing utilities on unsupported platforms', (
    tester,
  ) async {
    await tester.pumpWidget(
      dialog(
        open: () async =>
            Ok(ReportPicture.forTesting((_, _, _, _) async => lightPng, () {})),
      ),
    );
    await waitForImage(tester);
    expect(find.byType(ShareActionRow), findsOneWidget);
    expect(stories, findsNothing);
    expect(canAct(tester, copyButton), isTrue);
    expect(canSave(tester), isTrue);
    expect(canAct(tester, shareButton), isTrue);
  }, variant: TargetPlatformVariant.all(excluding: mobile));

  for (final size in [
    const Size(320, 640),
    const Size(360, 640),
    const Size(393, 852),
    const Size(640, 320),
    const Size(568, 320),
  ]) {
    for (final scale in [1.0, 2.5]) {
      for (final brightness in Brightness.values) {
        testWidgets(
          'share actions fit ${size.width}×${size.height}, ${scale}x in ${brightness.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await tester.pumpWidget(
              dialog(
                theme: AppTheme.of(brightness, contrast: ContrastStep.high),
                open: () async => Ok(
                  ReportPicture.forTesting(
                    (_, _, _, _) async => lightStory,
                    () {},
                    supportsProductionStory9By16: true,
                  ),
                ),
              ),
            );
            await waitForImage(tester);

            for (final (control, label, options) in [
              (
                appearanceControl,
                l10n.reportShareTheme,
                [l10n.reportShareFollowApp, l10n.themeLight, l10n.themeDark],
              ),
              (
                mapControl,
                l10n.reportShareMapMode,
                [
                  l10n.reportShareCluster,
                  l10n.reportShareStations,
                  l10n.reportShareTowns,
                ],
              ),
            ]) {
              await tapVisible(tester, control);
              final node = tester.getSemantics(control);
              expect(node.label, label);
              expect(node.flagsCollection.isExpanded, ui.Tristate.isTrue);
              expect(node.flagsCollection.isButton, isTrue);
              expect(node.rect.width, greaterThanOrEqualTo(48));
              expect(node.rect.height, greaterThanOrEqualTo(48));
              expect(
                find.descendant(of: control, matching: find.text(label)),
                findsNothing,
              );
              final pillText = find.descendant(
                of: control,
                matching: find.text(node.value),
              );
              expect(pillText, findsOneWidget);
              final colors = Theme.of(tester.element(control)).colorScheme;
              expect(
                tester
                    .renderObject<RenderParagraph>(pillText)
                    .text
                    .style!
                    .color,
                colors.onSecondaryContainer,
              );
              expect(
                find.descendant(
                  of: control,
                  matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
                ),
                findsOneWidget,
              );
              expect(
                tester
                    .getSemantics(choice(node.value))
                    .flagsCollection
                    .isSelected,
                ui.Tristate.isTrue,
              );
              expect(
                find.descendant(
                  of: choice(node.value),
                  matching: find.byIcon(Icons.check_rounded),
                ),
                findsOneWidget,
              );
              if (scale == 1) {
                final surface = find.descendant(
                  of: control,
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is Material && widget.shape is StadiumBorder,
                  ),
                );
                expect(
                  tester.getSize(surface).height,
                  inInclusiveRange(36, 40),
                );
              }
              for (final label in options) {
                final option = choice(label);
                final element = tester.element(option);
                await Scrollable.of(element).position
                    .ensureVisible(element.findRenderObject()!);
                await tester.pump();
                expect(option.hitTestable(), findsOneWidget, reason: label);
                expect(tester.getSize(option).height, greaterThanOrEqualTo(48));
              }
              await tapVisible(tester, control);
              expect(find.byType(MenuItemButton), findsNothing);
            }
            final labels = [
              l10n.reportShareCopy,
              l10n.reportShareSend,
              l10n.reportShareSave,
            ];
            await tester.ensureVisible(primary);
            await tester.pumpAndSettle();
            for (final (index, action) in actions.indexed) {
              expect(action.hitTestable(), findsOneWidget);
              final node = tester.getSemantics(action);
              expect(node.label, labels[index]);
              expect(node.flagsCollection.isButton, isTrue);
              expect(node.flagsCollection.isEnabled, ui.Tristate.isTrue);
              expect(node.rect.shortestSide, greaterThanOrEqualTo(48));
              expect(tester.getCenter(action).dy, tester.getCenter(primary).dy);
            }
            await tester.tap(primary);
            await tester.pumpAndSettle();
            for (final method in [stories, other]) {
              final element = tester.element(method);
              await Scrollable.of(element).position
                  .ensureVisible(element.findRenderObject()!);
              await tester.pump();
              expect(method.hitTestable(), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('long localized toolbar labels wrap at 320 points and 2.5x', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.padding = const FakeViewPadding(left: 14, top: 20, bottom: 24);
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const locale = Locale('fil');
    final strings = lookupAppLocalizations(locale);
    final display = DisplaySettings(SettingsStore.inMemory());
    addTearDown(display.dispose);
    await display.setContrast(ContrastStep.high);
    final theme = AppTheme.of(Brightness.light, contrast: display.contrast);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: display,
        child: MaterialApp(
          theme: theme,
          locale: locale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: EarthquakeShareCustomization(
                availableWidth: 320,
                appearanceOverride: null,
                mode: EqMapMode.stations,
                showsMap: true,
                enabled: true,
                onAppearanceChanged: (_) {},
                onModeChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final appearance = setting(strings.reportShareTheme);
    final map = setting(strings.reportShareMapMode);
    expect(
      tester.getTopLeft(appearance).dy < tester.getTopLeft(map).dy,
      isTrue,
    );
    await tapVisible(tester, appearance);
    for (final text in find.byType(Text).evaluate()) {
      final paragraph = text.findRenderObject()! as RenderParagraph;
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.width, lessThanOrEqualTo(320));
    }
    final followApp = choice(strings.reportShareFollowApp);
    expect(followApp.hitTestable(), findsOneWidget);
    final surface = menuSurface(followApp);
    final menu = tester.widget<Material>(surface);
    expect(
      (menu.shape! as OutlinedBorder).side.color,
      theme.colorScheme.outline,
    );
    expect(tester.getSize(surface).width, lessThanOrEqualTo(288));
    expect(
      find.descendant(
        of: followApp,
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    final first = tester.getRect(followApp);
    expect(first.height, greaterThanOrEqualTo(kMinInteractiveDimension));
    expect(first.top, greaterThan(tester.getBottomLeft(appearance).dy));
    expect(first.left, greaterThanOrEqualTo(22));
    final dark = choice(strings.themeDark);
    final darkElement = tester.element(dark);
    await Scrollable.of(darkElement).position
        .ensureVisible(darkElement.findRenderObject()!, alignment: 1);
    await tester.pump();
    expect(dark.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(dark).dy, lessThanOrEqualTo(616));
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview uses the whole image without a pixel-size caption', (
    tester,
  ) async {
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, _) async => lightStory,
            () {},
            supportsProductionStory9By16: true,
          ),
        ),
      ),
    );
    await waitForImage(tester);
    final image = find.byType(RawImage);
    expect(tester.getSize(image).aspectRatio, closeTo(9 / 16, 0.001));
    expect(tester.widget<RawImage>(image).fit, BoxFit.contain);
    expect(find.text('1080 × 1920'), findsNothing);
  });

  testWidgets(
    'anchored menus switch and dismiss without layout or render work',
    (tester) async {
      var renders = 0;
      await tester.pumpWidget(
        dialog(
          modal: true,
          theme: AppTheme.light,
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, _, _, _) async {
                renders++;
                return lightStory;
              },
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      await tapVisible(tester, find.text('Open share sheet'));
      await tester.pump(const Duration(milliseconds: 400));
      await waitForImage(tester);
      final image = find.byType(RawImage);
      final actions = find.byType(ShareActionRow);
      final previewRect = tester.getRect(image);
      final actionsRect = tester.getRect(actions);
      void expectStableLayout() {
        expect(tester.getRect(image), previewRect);
        expect(tester.getRect(actions), actionsRect);
      }

      expect(
        tester.getBottomLeft(toolbar).dy,
        lessThan(tester.getTopLeft(image).dy),
      );
      FocusNode focus(Finder button) =>
          tester.widget<FilledButton>(button).focusNode!;
      focus(appearanceControl).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focus(mapControl).hasFocus, isTrue);

      await tapVisible(tester, appearanceControl);
      final surface = menuSurface(choice(l10n.reportShareFollowApp));
      final menu = tester.widget<Material>(surface);
      expect(menu.color, AppTheme.light.colorScheme.surfaceContainer);
      expect(menu.elevation, 1);
      expect((menu.shape! as OutlinedBorder).side, BorderSide.none);
      expect(
        tester.getBottomLeft(choice(l10n.themeDark)).dy,
        lessThan(tester.getTopLeft(appearanceControl).dy),
      );
      expectStableLayout();
      await tapVisible(tester, mapControl);
      expect(choice(l10n.reportShareFollowApp), findsNothing);
      expect(choice(l10n.reportShareStations), findsOneWidget);
      expectStableLayout();
      await tapVisible(tester, mapControl);
      expect(find.byType(MenuItemButton), findsNothing);
      expectStableLayout();

      await tapVisible(tester, appearanceControl);
      await tester.tapAt(tester.getTopLeft(image) + const Offset(12, 12));
      await tester.pump();
      expect(find.byType(MenuItemButton), findsNothing);
      expectStableLayout();

      await tapVisible(tester, appearanceControl);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(find.byType(EarthquakeShareSheet), findsOneWidget);
      expectStableLayout();

      focus(mapControl).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      bool hasMenuFocus(Finder option) => tester
          .widget<TextButton>(
            find.descendant(of: option, matching: find.byType(TextButton)),
          )
          .focusNode!
          .hasFocus;
      await tester.pump();
      expect(hasMenuFocus(choice(l10n.reportShareStations)), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(hasMenuFocus(choice(l10n.reportShareTowns)), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(focus(mapControl).hasFocus, isTrue);
      expect(find.byType(MenuItemButton), findsNothing);

      await selectFormat(tester, '9:16');
      await choose(tester, appearanceControl, l10n.reportShareFollowApp);
      await choose(tester, mapControl, l10n.reportShareStations);
      expect(find.byType(MenuItemButton), findsNothing);
      expectStableLayout();
      expect(renders, 1);
      expect(canSave(tester), isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EarthquakeShareSheet), findsNothing);
    },
  );

  testWidgets('Follow App responds to effective theme and respects overrides', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final renders = <EqTheme>[];
    Future<Result<ReportPicture>> open() async => Ok(
      ReportPicture.forTesting(
        (_, _, theme, _) async {
          renders.add(theme);
          return theme == EqTheme.dark ? darkStory : lightStory;
        },
        () {},
        supportsProductionStory9By16: true,
      ),
    );
    Future<void> setAppMode(ThemeMode mode) async {
      await tester.pumpWidget(
        dialog(
          open: open,
          themeMode: mode,
          theme: AppTheme.of(Brightness.light),
          darkTheme: AppTheme.of(Brightness.dark),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await waitForImage(tester);
    }

    await setAppMode(ThemeMode.dark);
    expect(renders, [EqTheme.dark]);
    expect(await previewPixel(tester), 0x17263AFF);
    await choose(tester, appearanceControl, l10n.themeDark);
    expect(canSave(tester), isTrue);
    await setAppMode(ThemeMode.light);
    expect(renders, [EqTheme.dark]);
    expect(await previewPixel(tester), 0x17263AFF);
    await choose(tester, appearanceControl, l10n.reportShareFollowApp);
    expect(canSave(tester), isFalse);
    await waitForImage(tester);
    expect(renders, [EqTheme.dark, EqTheme.light]);
    expect(await previewPixel(tester), 0x445566FF);
    await setAppMode(ThemeMode.dark);
    expect(renders, [EqTheme.dark, EqTheme.light]);
    expect(await previewPixel(tester), 0x17263AFF);
  });

  testWidgets('initial format follows the renderer capabilities', (
    tester,
  ) async {
    for (final supported in [false, true]) {
      final requests = <(EqShareFormat, EqMapMode, EqTheme)>[];
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, mode, theme, format) async {
                requests.add((format, mode, theme));
                return supported ? lightStory : lightPng;
              },
              () {},
              supportsProductionStory9By16: supported,
              supportsLandscape16By9: false,
            ),
          ),
        ),
      );
      await waitForImage(tester);
      final expected = supported
          ? EqShareFormat.story9By16
          : EqShareFormat.information4By5;
      expect(requests, [
        (
          expected,
          supported ? EqMapMode.stations : EqMapMode.cluster,
          EqTheme.light,
        ),
      ]);
      expect(
        tester.getSemantics(appearanceControl).value,
        l10n.reportShareFollowApp,
      );
      expect(
        tester.getSemantics(mapControl).value,
        supported ? l10n.reportShareStations : l10n.reportShareNoMap,
      );
      final size = tester.getSize(find.byType(RawImage));
      expect(
        size.aspectRatio,
        closeTo(expected.width / expected.height, 0.001),
      );
      expect(
        tester.widget<RawImage>(find.byType(RawImage)).fit,
        BoxFit.contain,
      );
      expect(formatButton('9:16'), supported ? findsOneWidget : findsNothing);
      expect(formatButton('16:9'), findsNothing);
      expect(formatButton('4:5'), findsOneWidget);
      expect(
        tester
            .getSemantics(formatButton(supported ? '9:16' : '4:5'))
            .flagsCollection
            .isSelected,
        ui.Tristate.isTrue,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('empty renderer capabilities disable all customization', (
    tester,
  ) async {
    var renders = 0;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, _) async {
              renders++;
              return lightPng;
            },
            () {},
            supportsLandscape16By9: false,
            supportsInformation4By5: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.reportShareRendererIncompatible), findsOneWidget);
    for (final control in [
      formatButton('9:16'),
      formatButton('4:5'),
      formatButton('16:9'),
      appearanceControl,
      mapControl,
    ]) {
      expect(tester.widget<ButtonStyleButton>(control).onPressed, isNull);
      await tester.tap(control);
      await tester.pump();
    }
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.text(l10n.reportShareRendererIncompatible), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    expect(canSave(tester), isFalse);
    expect(renders, 0);
  });

  testWidgets('uses 16:9 when it is the only available format', (tester) async {
    final landscape = (await tester.runAsync(
      () =>
          _fixturePng(const ui.Color(0xFF112233), EqShareFormat.landscape16By9),
    ))!;
    final requests = <(EqShareFormat, EqMapMode)>[];
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, mode, _, format) async {
              requests.add((format, mode));
              return landscape;
            },
            () {},
            supportsInformation4By5: false,
          ),
        ),
      ),
    );
    await waitForImage(tester);
    expect(requests, [(EqShareFormat.landscape16By9, EqMapMode.stations)]);
    expect(
      tester.getSemantics(formatButton('16:9')).flagsCollection.isSelected,
      ui.Tristate.isTrue,
    );
    expect(formatButton('4:5'), findsNothing);
    expect(formatButton('9:16'), findsNothing);
  });

  for (final (format, label) in [
    (EqShareFormat.landscape16By9, '16:9'),
    (EqShareFormat.story9By16, '9:16'),
  ]) {
    testWidgets('$label coverage failure requires explicit fallback', (
      tester,
    ) async {
      final saver = _Saver();
      final requests = <(EqShareFormat, EqTheme)>[];
      await tester.pumpWidget(
        dialog(
          saver: saver,
          open: () async => Ok(
            ReportPicture.forTesting(
              (json, mode, theme, requested) async {
                expect(json, input.bytes);
                requests.add((requested, theme));
                if (requested != EqShareFormat.information4By5) {
                  throw const ReportPictureFailure(
                    ReportPictureFailureReason
                        .basemapCoverageOutsideVerifiedRegion,
                    'basemap_coverage_outside_verified_region',
                    nativeStatus: -3,
                  );
                }
                return theme == EqTheme.dark ? darkPng : lightPng;
              },
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (format == EqShareFormat.landscape16By9) {
        await selectFormat(tester, label);
        await tester.pumpAndSettle();
      }

      expect(find.text(l10n.reportShareCoverageTitle), findsOneWidget);
      expect(find.text(l10n.reportShareCoverageMessage), findsOneWidget);
      expect(
        tester.getSemantics(formatButton(label)).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      expect(find.byType(RawImage), findsNothing);
      expect(canSave(tester), isFalse);
      expect(retry, findsNothing);
      expect(requests.last, (format, EqTheme.light));

      // A different theme forces a fresh information-card render later.
      await choose(tester, appearanceControl, l10n.themeDark);
      await tester.pumpAndSettle();

      expect(canAct(tester, copyButton), isFalse);
      expect(canAct(tester, shareButton), isFalse);

      final fallback = find.text(l10n.reportShareSwitchToInformationCard);
      expect(fallback, findsOneWidget);
      await tester.ensureVisible(fallback);
      await tester.tap(fallback);
      await waitForImage(tester);

      expect(find.text(l10n.reportShareCoverageTitle), findsNothing);
      expect(
        tester.getSemantics(formatButton('4:5')).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
      await tapVisible(tester, save);
      await tester.pump();
      expect(saver.saved, darkPng);

      expect(requests, [
        (EqShareFormat.story9By16, EqTheme.light),
        if (format != EqShareFormat.story9By16) (format, EqTheme.light),
        (format, EqTheme.dark),
        (EqShareFormat.information4By5, EqTheme.dark),
      ]);
    });
  }

  testWidgets('a late coverage failure cannot replace the current card', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    final requests = <EqShareFormat>[];

    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, format) async {
              requests.add(format);
              return format == EqShareFormat.information4By5
                  ? lightPng
                  : pending.future;
            },
            () {},
            supportsProductionStory9By16: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(requests.last, EqShareFormat.story9By16);
    expect(canSave(tester), isFalse);

    await selectFormat(tester, '4:5');
    expect(canSave(tester), isFalse);
    pending.completeError(
      const ReportPictureFailure(
        ReportPictureFailureReason.basemapCoverageOutsideVerifiedRegion,
        'basemap_coverage_outside_verified_region',
        nativeStatus: -3,
      ),
    );
    await waitForImage(tester);

    expect(find.text(l10n.reportShareCoverageTitle), findsNothing);
    expect(canSave(tester), isTrue);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    expect(tester.takeException(), isNull);
  });

  testWidgets('both themes export the identical bytes shown in the preview', (
    tester,
  ) async {
    final saver = _Saver();
    final requests = <(EqTheme, EqShareFormat)>[];
    Uint8List? shared;
    var released = 0;
    await tester.pumpWidget(
      dialog(
        saver: saver,
        open: () async => Ok(
          ReportPicture.forTesting((json, _, theme, format) async {
            expect(json, input.bytes);
            requests.add((theme, format));
            return theme == EqTheme.light ? lightPng : darkPng;
          }, () => released++),
        ),
        share: (params) async {
          expect(params.files!.single.mimeType, 'image/png');
          expect(params.fileNameOverrides!.single, endsWith('-dark-4x5.png'));
          expect(params.sharePositionOrigin!.isEmpty, isFalse);
          shared = await params.files!.single.readAsBytes();
          return const ShareResult('', ShareResultStatus.dismissed);
        },
      ),
    );
    await waitForImage(tester);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    final copy = copyButton;
    expect(stories, findsNothing);
    expect(tester.getCenter(copy).dy, tester.getCenter(save).dy);
    expect(tester.getCenter(save).dy, tester.getCenter(shareButton).dy);

    await choose(tester, appearanceControl, l10n.themeDark);
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(canSave(tester), isFalse);
    await waitForImage(tester);
    expect(await previewPixel(tester), 0x000000FF);
    await tapVisible(tester, save);
    await tester.pump();
    expect(saver.saved, darkPng);
    expect(find.text(l10n.reportDetailImageSaved), findsOneWidget);
    await selectMethod(tester, other);
    await tester.pump();
    expect(shared, darkPng);
    expect(find.text(l10n.reportShareExportFailed), findsNothing);
    expect(released, 0, reason: 'the sheet keeps its renderer until it closes');
    expect(requests, [
      (EqTheme.light, EqShareFormat.information4By5),
      (EqTheme.dark, EqShareFormat.information4By5),
    ]);
  });

  testWidgets('retained preview exposes one updating semantics state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final pending = Completer<Uint8List>();
      await tester.pumpWidget(
        dialog(
          open: () async => Ok(
            ReportPicture.forTesting(
              (_, _, theme, _) => theme == EqTheme.dark
                  ? pending.future
                  : Future.value(lightStory),
              () {},
              supportsProductionStory9By16: true,
            ),
          ),
        ),
      );
      await waitForImage(tester);

      final completed = find.bySemanticsLabel(l10n.reportSharePreview);
      final updating = find.bySemanticsLabel(l10n.reportSharePreviewUpdating);
      final image = preview(tester);
      final previewId = tester.getSemantics(completed).id;
      expect(updating, findsNothing);

      await choose(tester, appearanceControl, l10n.themeDark);
      expect(completed, findsNothing);
      final updatingNode = tester.getSemantics(updating);
      expect(updatingNode.id, previewId);
      expect(updatingNode.flagsCollection.isLiveRegion, isTrue);
      expect(updatingNode.flagsCollection.isImage, isTrue);
      expect(preview(tester), same(image));
      for (final action in [copyButton, save, shareButton]) {
        expect(canAct(tester, action), isFalse);
      }

      await choose(tester, mapControl, l10n.reportShareCluster);
      await choose(tester, mapControl, l10n.reportShareTowns);
      expect(tester.getSemantics(updating).id, previewId);
      expect(preview(tester), same(image));
      expect(canSave(tester), isFalse);

      pending.complete(darkStory);
      await waitForImage(tester);
      expect(updating, findsNothing);
      expect(tester.getSemantics(completed).id, previewId);
      expect(await previewPixel(tester), 0x17263AFF);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('switching layout and map style invalidates previous export', (
    tester,
  ) async {
    final landscape = await tester.runAsync(
      () =>
          _fixturePng(const ui.Color(0xffeeeeee), EqShareFormat.landscape16By9),
    );
    final requests = <(EqShareFormat, EqMapMode, EqTheme)>[];
    final stationResult = Completer<Uint8List>();
    final saver = _Saver();
    await tester.pumpWidget(
      dialog(
        saver: saver,
        open: () async => Ok(
          ReportPicture.forTesting((_, mode, theme, format) async {
            requests.add((format, mode, theme));
            if (mode == EqMapMode.stations) return stationResult.future;
            return format == EqShareFormat.landscape16By9
                ? landscape!
                : lightPng;
          }, () {}),
        ),
      ),
    );
    await waitForImage(tester);
    expect(tester.getSemantics(mapControl).value, l10n.reportShareNoMap);
    await selectFormat(tester, '16:9');
    expect(canSave(tester), isFalse);
    stationResult.complete(landscape!);
    await waitForImage(tester);
    await choose(tester, mapControl, l10n.reportShareCluster);
    expect(canSave(tester), isFalse);
    await selectFormat(tester, '4:5');
    await waitForImage(tester);
    await tapVisible(tester, save);
    await tester.pump();
    expect(saver.saved, lightPng);
    expect(requests, [
      (EqShareFormat.information4By5, EqMapMode.cluster, EqTheme.light),
      (EqShareFormat.landscape16By9, EqMapMode.stations, EqTheme.light),
      (EqShareFormat.landscape16By9, EqMapMode.cluster, EqTheme.light),
    ]);
  });

  for (final snapshot in [source, historical]) {
    testWidgets(
      'exports the preview through supported actions for ${snapshot.reportId}',
      (tester) async {
        final landscape = (await tester.runAsync(
          () => _fixturePng(
            const ui.Color(0xFF112233),
            EqShareFormat.landscape16By9,
          ),
        ))!;
        const channel = MethodChannel('com.exptech.dpip/image_saver');
        final messenger = tester.binding.defaultBinaryMessenger;
        Uint8List? copied;
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'copyPng');
          copied = call.arguments as Uint8List;
          return true;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        const storiesChannel = MethodChannel(
          'com.exptech.dpip/instagram_stories',
        );
        final handoffs = <Map<Object?, Object?>>[];
        messenger.setMockMethodCallHandler(storiesChannel, (call) async {
          if (call.method == 'isAvailable') return true;
          if (call.method == 'preparePng') {
            handoffs.add(call.arguments as Map<Object?, Object?>);
            return 'prepared';
          }
          expect(call.method, 'sharePng');
          expect(call.arguments, 'prepared');
          return true;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(storiesChannel, null),
        );
        final saver = _Saver();
        Uint8List? shared;
        String? shareName;
        final requests = <(EqShareFormat, EqMapMode)>[];
        await tester.pumpWidget(
          dialog(
            saver: saver,
            report: snapshot.report,
            evidence: Ok(snapshot),
            open: () async => Ok(
              ReportPicture.forTesting(
                (bytes, mode, _, format) async {
                  expect(bytes, adaptEarthquakeShareSnapshotV3(snapshot).bytes);
                  requests.add((format, mode));
                  return switch (format) {
                    EqShareFormat.story9By16 => lightStory,
                    EqShareFormat.information4By5 => lightPng,
                    EqShareFormat.landscape16By9 => landscape,
                  };
                },
                () {},
                supportsProductionStory9By16: true,
                supportsLegacyIntensity: true,
              ),
            ),
            share: (params) async {
              expect(params.files!.single.mimeType, 'image/png');
              expect(params.sharePositionOrigin!.isEmpty, isFalse);
              shareName = params.fileNameOverrides!.single;
              shared = await params.files!.single.readAsBytes();
              return const ShareResult('', ShareResultStatus.dismissed);
            },
          ),
        );

        for (final (ratio, png, pixel, suffix) in [
          ('9:16', lightStory, 0x445566FF, '-9x16-stations.png'),
          ('16:9', landscape, 0x112233FF, '-16x9-stations.png'),
          ('4:5', lightPng, 0xFFFFFFFF, '-4x5.png'),
        ]) {
          if (ratio != '9:16') await selectFormat(tester, ratio);
          await waitForImage(tester);
          expect(await previewPixel(tester), pixel);
          final image = preview(tester);
          final instagram = stories;
          if (ratio == '16:9') {
            expect(
              tester.getSemantics(primary).flagsCollection.isExpanded,
              ui.Tristate.none,
            );
            expect(handoffs, hasLength(1));
          } else {
            await selectMethod(tester, instagram);
            expect(
              handoffs.last['mode'],
              ratio == '9:16' ? 'background' : 'sticker',
            );
            expect(handoffs.last['png'], png);
            expect(find.text(l10n.reportShareInstagramOpened), findsOneWidget);
          }
          await tapVisible(tester, copyButton);
          expect(copied, png);
          await tapVisible(tester, save);
          expect(saver.saved, png);
          if (ratio == '16:9') {
            await tapVisible(tester, primary);
          } else {
            await selectMethod(tester, other);
          }
          expect(shared, png);
          expect(shareName, endsWith(suffix));
          expect(preview(tester), same(image));
        }
        expect(handoffs, hasLength(2));
        expect(requests, [
          (EqShareFormat.story9By16, EqMapMode.stations),
          (EqShareFormat.landscape16By9, EqMapMode.stations),
          (EqShareFormat.information4By5, EqMapMode.cluster),
        ]);
      },
    );
  }

  testWidgets(
    'rechecks legacy support before cache hits on report replacement',
    (tester) async {
      final rendered = <Uint8List>[];
      final renderer = ReportPicture.forTesting((bytes, _, _, _) async {
        rendered.add(bytes);
        return lightPng;
      }, () {});
      Widget show(CoreEarthquakeReportSnapshot snapshot) => dialog(
        report: snapshot.report,
        evidence: Ok(snapshot),
        open: () async => Ok(renderer),
      );
      await tester.pumpWidget(show(source));
      await waitForImage(tester);
      await tester.pumpWidget(show(historical));
      await tester.pumpAndSettle();
      expect(find.text(l10n.reportShareRendererIncompatible), findsOneWidget);
      expect(find.byType(RawImage), findsNothing);
      expect(canSave(tester), isFalse);
      expect(rendered, [input.bytes]);
      await tester.pumpWidget(show(source));
      await waitForImage(tester);
      expect(canSave(tester), isTrue);
      expect(rendered, [input.bytes, input.bytes]);
    },
  );

  testWidgets(
    'isolates modern and distinct historical previews on one renderer',
    (tester) async {
      final chichi = CoreEarthquakeReportSnapshot.decode(
        File(
          'test/features/earthquake/domain/fixtures/share_input_v3/raw/088043-1999-0921-014715.json',
        ).readAsBytesSync(),
        requestedReportId: '088043-1999-0921-014715',
      );
      final rendered = <Uint8List>[];
      final renderer = ReportPicture.forTesting(
        (bytes, _, _, _) async {
          rendered.add(bytes);
          return rendered.length.isOdd ? lightPng : darkPng;
        },
        () {},
        supportsLegacyIntensity: true,
      );
      for (final snapshot in [source, historical, chichi]) {
        await tester.pumpWidget(
          dialog(
            report: snapshot.report,
            evidence: Ok(snapshot),
            open: () async => Ok(renderer),
          ),
        );
        await waitForImage(tester);
        expect(rendered.last, adaptEarthquakeShareSnapshotV3(snapshot).bytes);
        expect(
          await previewPixel(tester),
          snapshot == historical ? 0x000000FF : 0xFFFFFFFF,
        );
      }
      expect(rendered, hasLength(3));
    },
  );

  testWidgets('reuses completed format, mode and theme combinations', (
    tester,
  ) async {
    final landscape = await tester.runAsync(
      () =>
          _fixturePng(const ui.Color(0xffeeeeee), EqShareFormat.landscape16By9),
    );
    var renders = 0;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting((_, _, theme, format) async {
            renders++;
            return format == EqShareFormat.landscape16By9
                ? landscape!
                : theme == EqTheme.light
                ? lightPng
                : darkPng;
          }, () {}),
        ),
      ),
    );
    await waitForImage(tester);
    expect(await previewPixel(tester), 0xFFFFFFFF);

    Future<void> select(Finder control, String label) async {
      await choose(tester, control, label);
      await waitForImage(tester);
    }

    await selectFormat(tester, '16:9');
    await waitForImage(tester);
    await select(mapControl, l10n.reportShareStations);
    await select(appearanceControl, l10n.themeDark);
    final landscapeWidth = preview(tester).width;
    await select(appearanceControl, l10n.themeLight);
    await select(mapControl, l10n.reportShareCluster);
    await select(mapControl, l10n.reportShareStations);
    await select(appearanceControl, l10n.themeDark);
    expect(preview(tester).width, landscapeWidth);
    expect(renders, 4);
    await selectFormat(tester, '4:5');
    await waitForImage(tester);
    expect(await previewPixel(tester), 0x000000FF);
    final darkCard = preview(tester);
    await choose(tester, appearanceControl, l10n.themeLight);
    await tester.pump();
    expect(preview(tester), same(darkCard));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(canSave(tester), isFalse);
    await waitForImage(tester);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    expect(renders, 5);

    // The preview's live bytes survive memory pressure, but other selections
    // need to render again.
    final observer = tester.state(
      find.byType(EarthquakeShareSheet),
    ) as WidgetsBindingObserver;
    final card = preview(tester);
    observer.didHaveMemoryPressure();
    expect(preview(tester), same(card));
    await select(appearanceControl, l10n.themeDark);
    expect(renders, 6);
  });

  testWidgets('joining the same in-flight render skips a queued selection', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    final requests = <EqTheme>[];
    var releases = 0;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting((_, _, theme, _) {
            requests.add(theme);
            return pending.future;
          }, () => releases++),
        ),
      ),
    );
    await choose(tester, appearanceControl, l10n.themeDark);
    await tester.pump();
    await choose(tester, appearanceControl, l10n.themeLight);
    await tester.pump();
    expect(requests, [EqTheme.light]);
    expect(canSave(tester), isFalse);
    pending.complete(lightPng);
    await waitForImage(tester);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    expect(requests, [EqTheme.light]);
    expect(releases, 0, reason: 'the renderer lives as long as the sheet');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 1);
  });

  testWidgets('one renderer serves every render and closes with the sheet', (
    tester,
  ) async {
    var opens = 0;
    var renders = 0;
    var releases = 0;
    await tester.pumpWidget(
      dialog(
        open: () async {
          opens++;
          return Ok(
            ReportPicture.forTesting((_, _, theme, _) async {
              renders++;
              return theme == EqTheme.light ? lightPng : darkPng;
            }, () => releases++),
          );
        },
      ),
    );
    await waitForImage(tester);
    await choose(tester, appearanceControl, l10n.themeDark);
    await tester.pump();
    await waitForImage(tester);
    expect(await previewPixel(tester), 0x000000FF);
    expect(renders, 2);
    expect(opens, 1, reason: 'opening loads the fonts and the native renderer');
    expect(releases, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 1);
  });

  testWidgets('a failed open is not kept, so a retry opens again', (
    tester,
  ) async {
    var opens = 0;
    await tester.pumpWidget(
      dialog(
        open: () async => ++opens == 1
            ? const Err(
                ReportPictureFailure(
                  ReportPictureFailureReason.renderFailed,
                  'not yet',
                ),
              )
            : Ok(
                ReportPicture.forTesting((_, _, _, _) async => lightPng, () {}),
              ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pump();
    await waitForImage(tester);
    expect(opens, 2);
  });

  testWidgets(
    'a new body hash invalidates the cache even with the same model',
    (tester) async {
      final revision = CoreEarthquakeReportSnapshot.decode(
        Uint8List.fromList([
          ...File(
            'test/features/earthquake/domain/fixtures/share_input/exptech-modern.json',
          ).readAsBytesSync(),
          32,
        ]),
        requestedReportId: source.report.id,
      );
      expect(revision.report, source.report);
      final updated = adaptEarthquakeShareSnapshotV3(revision);
      expect(updated.contentSha256, isNot(input.contentSha256));
      final rendered = <(EqTheme, Uint8List)>[];
      Future<Result<ReportPicture>> open() async => Ok(
        ReportPicture.forTesting((bytes, _, theme, _) async {
          rendered.add((theme, bytes));
          return theme == EqTheme.light ? lightPng : darkPng;
        }, () {}),
      );
      await tester.pumpWidget(dialog(open: open));
      await waitForImage(tester);
      await choose(tester, appearanceControl, l10n.themeDark);
      await waitForImage(tester);
      expect(rendered, hasLength(2));
      await tester.pumpWidget(dialog(evidence: Ok(revision), open: open));
      await waitForImage(tester);
      await choose(tester, appearanceControl, l10n.themeLight);
      await waitForImage(tester);
      expect(rendered.map((render) => render.$1), [
        EqTheme.light,
        EqTheme.dark,
        EqTheme.dark,
        EqTheme.light,
      ]);
      expect(rendered[0].$2, input.bytes);
      expect(rendered[2].$2, updated.bytes);
    },
  );

  testWidgets('failed images are not cached and a retry can succeed', (
    tester,
  ) async {
    var renders = 0;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting((_, _, _, _) async {
            if (++renders == 1) throw StateError('render failed');
            return lightPng;
          }, () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.reportShareRenderFailed), findsOneWidget);
    await tester.tap(retry);
    await waitForImage(tester);
    expect(await previewPixel(tester), 0xFFFFFFFF);
    expect(renders, 2);
  });

  testWidgets('large text keeps map choices and export reachable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final saver = _Saver();
    await tester.pumpWidget(
      dialog(
        saver: saver,
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, theme, _) async =>
                theme == EqTheme.dark ? darkStory : lightStory,
            () {},
            supportsProductionStory9By16: true,
          ),
        ),
      ),
    );
    await waitForImage(tester);
    expect(find.bySemanticsLabel(l10n.reportSharePreview), findsOneWidget);
    await tapVisible(tester, mapControl);
    final stations = choice(l10n.reportShareStations);
    await tester.ensureVisible(stations);
    await tester.pump();
    expect(
      tester.getSemantics(stations).flagsCollection.isSelected,
      ui.Tristate.isTrue,
    );
    await tapVisible(tester, choice(l10n.reportShareTowns));
    await waitForImage(tester);
    await choose(tester, appearanceControl, l10n.themeDark);
    await waitForImage(tester);
    await tapVisible(tester, save);
    expect(saver.saved, darkStory);
    expect(tester.takeException(), isNull);
  });

  testWidgets('report replacement clears an earlier result and actions', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    var disposed = false;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, _) => pending.future,
            () => disposed = true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(
      dialog(report: historical.report, evidence: Ok(historical)),
    );
    pending.complete(lightPng);
    await tester.pumpAndSettle();
    // The renderer is not the report's: it stays for the sheet's next render.
    expect(disposed, isFalse);
    expect(find.text(l10n.reportShareRendererIncompatible), findsOneWidget);
    expect(tester.widget<FilledButton>(formatButton('9:16')).onPressed, isNull);
    expect(find.byType(RawImage), findsNothing);
    expect(canSave(tester), isFalse);
    expect(canAct(tester, shareButton), isFalse);
  });

  testWidgets('timeout discards an in-flight result and allows retry', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    var opens = 0;
    var renders = 0;
    var releases = 0;
    await tester.pumpWidget(
      dialog(
        timeout: const Duration(seconds: 1),
        open: () async {
          opens++;
          return Ok(
            ReportPicture.forTesting(
              (_, _, _, _) async => ++renders == 1 ? pending.future : darkPng,
              () => releases++,
            ),
          );
        },
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.reportShareTimeout), findsOneWidget);
    await tester.tap(retry);
    await tester.pump();
    // The retry waits behind the timed-out native call it cannot cancel.
    expect(renders, 1);
    pending.complete(lightPng);
    await waitForImage(tester);
    expect(renders, 2);
    expect(opens, 1);
    expect(releases, 0);
    expect(await previewPixel(tester), 0x000000FF);
  });

  testWidgets('closing during Rust work still releases the handle', (
    tester,
  ) async {
    final pending = Completer<Uint8List>();
    var released = false;
    await tester.pumpWidget(
      dialog(
        open: () async => Ok(
          ReportPicture.forTesting(
            (_, _, _, _) => pending.future,
            () => released = true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    expect(released, isFalse);
    pending.complete(lightPng);
    await tester.pump();
    expect(released, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reopening the sheet renders a new preview session', (
    tester,
  ) async {
    final requests = <(EqShareFormat, EqMapMode, EqTheme)>[];
    final landscape = (await tester.runAsync(
      () =>
          _fixturePng(const ui.Color(0xffeeeeee), EqShareFormat.landscape16By9),
    ))!;
    Future<Result<ReportPicture>> open() async => Ok(
      ReportPicture.forTesting(
        (_, mode, theme, format) async {
          requests.add((format, mode, theme));
          return format == EqShareFormat.landscape16By9
              ? landscape
              : lightStory;
        },
        () {},
        supportsProductionStory9By16: true,
      ),
    );
    await tester.pumpWidget(dialog(open: open, modal: true));
    final openButton = find.text('Open share sheet');
    await tapVisible(tester, openButton);
    await tester.pump(const Duration(milliseconds: 400));
    await waitForImage(tester);
    await selectFormat(tester, '16:9');
    await waitForImage(tester);
    await choose(tester, mapControl, l10n.reportShareTowns);
    await waitForImage(tester);
    await choose(tester, appearanceControl, l10n.themeDark);
    await waitForImage(tester);
    expect(requests.last, (
      EqShareFormat.landscape16By9,
      EqMapMode.towns,
      EqTheme.dark,
    ));
    expect(
      tester.getSize(find.byType(RawImage)).aspectRatio,
      closeTo(16 / 9, 0.001),
    );
    await tapVisible(tester, mapControl);
    final close = find.byTooltip(l10n.commonClose);
    await tapVisible(tester, close);
    expect(find.byType(MenuItemButton), findsNothing);
    await tapVisible(tester, close);
    await tester.pumpAndSettle();
    expect(find.byType(EarthquakeShareSheet), findsNothing);

    await tapVisible(tester, openButton);
    await tester.pump(const Duration(milliseconds: 400));
    await waitForImage(tester);
    expect(requests.last, requests.first);
    expect(requests.last, (
      EqShareFormat.story9By16,
      EqMapMode.stations,
      EqTheme.light,
    ));
    expect(
      tester.getSemantics(appearanceControl).value,
      l10n.reportShareFollowApp,
    );
    expect(find.byType(MenuItemButton), findsNothing);
    expect(requests, hasLength(5));
  });

  testWidgets('an unsupported locale is rejected before sharing', (
    tester,
  ) async {
    await tester.pumpWidget(
      dialog(
        locale: const Locale('en'),
        evidence: const Err(DecodeFailure('Invalid source evidence')),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        lookupAppLocalizations(const Locale('en'))
            .reportShareUnsupportedLanguage,
      ),
      findsOneWidget,
    );
  });

  for (final (reason, message) in [
    (
      ReportPictureFailureReason.unavailable,
      l10n.reportShareRendererUnavailable,
    ),
    (
      ReportPictureFailureReason.unsupportedAbi,
      l10n.reportShareRendererIncompatible,
    ),
    (
      ReportPictureFailureReason.unsupportedFeature,
      l10n.reportShareRendererIncompatible,
    ),
  ]) {
    testWidgets('shows a native ${reason.name} state', (tester) async {
      const error = 'Native image renderer unavailable in this test';
      await tester.pumpWidget(
        dialog(
          open: () async =>
              reason == ReportPictureFailureReason.unsupportedFeature
              ? Ok(
                  ReportPicture.forTesting(
                    (_, _, _, _) async =>
                        throw ReportPictureFailure(reason, error),
                    () {},
                  ),
                )
              : Err(ReportPictureFailure(reason, error)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(retry, findsNothing);
      expect(canSave(tester), isFalse);
    });
  }

  testWidgets('floating feedback survives pending work and rapid replacement', (
    tester,
  ) async {
    final pending = Completer<ShareResult>();
    final saver = _Saver();
    await openModal(
      tester,
      const Size(390, 844),
      1,
      Brightness.light,
      saver: saver,
      share: (_) => pending.future,
    );
    final bounds = geometry(tester);
    final saved = find.text(l10n.reportDetailImageSaved);
    final failed = find.text(l10n.reportShareExportFailed);
    final snack = find.byType(SnackBar);
    await tapVisible(tester, save);
    await tester.pumpAndSettle();
    expect(saved, findsOneWidget);
    await selectMethod(tester, other);
    expect(saved, findsOneWidget);
    pending.complete(const ShareResult('', ShareResultStatus.unavailable));
    await tester.pump();
    expect(saved, findsNothing);
    expect(failed, findsOneWidget);
    await tester.tap(save);
    await tester.pump();
    expect(failed, findsNothing);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved, findsOneWidget);
    expect(tester.widget<SnackBar>(snack).behavior, SnackBarBehavior.floating);
    expect(geometry(tester), bounds);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(snack, findsNothing);
    expect(geometry(tester), bounds);
  });

  for (final invalidation in ['pop', 'unmount', 'resume']) {
    testWidgets('late export feedback is ignored after $invalidation', (
      tester,
    ) async {
      final pending = Completer<ShareResult>();
      await openModal(
        tester,
        const Size(390, 844),
        1,
        Brightness.light,
        share: (_) => pending.future,
      );
      await selectMethod(tester, other);
      switch (invalidation) {
        case 'pop':
          Navigator.of(tester.element(primary)).pop();
        case 'unmount':
          await tester.pumpWidget(const SizedBox.shrink());
        case 'resume':
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
      }
      pending.complete(const ShareResult('', ShareResultStatus.unavailable));
      await tester.pump();
      expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('export failures keep the successful PNG available', (
    tester,
  ) async {
    final saver = _Saver()..error = PlatformException(code: 'write-failed');
    await tester.pumpWidget(
      dialog(
        saver: saver,
        open: () async =>
            Ok(ReportPicture.forTesting((_, _, _, _) async => lightPng, () {})),
        share: (_) async => throw PlatformException(code: 'share-failed'),
      ),
    );
    await waitForImage(tester);
    final image = preview(tester);
    await tapVisible(tester, save);
    await tester.pump();
    expect(find.text(l10n.reportDetailImageSaveFailed), findsOneWidget);
    await selectMethod(tester, other);
    await tester.pump();
    expect(find.text(l10n.reportShareExportFailed), findsOneWidget);
    expect(preview(tester), same(image));

    saver.error = null;
    await tapVisible(tester, save);
    await tester.pump();
    expect(saver.saved, lightPng);
    expect(find.text(l10n.reportDetailImageSaved), findsOneWidget);
  });

  for (final (reply, message) in [
    (true, '已複製圖片'),
    (false, null),
    (null, '無法複製圖片'),
  ]) {
    testWidgets('copy uses the current PNG and reports native reply $reply', (
      tester,
    ) async {
      const channel = MethodChannel('com.exptech.dpip/image_saver');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        if (reply == null) throw PlatformException(code: 'copy_failed');
        return reply;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      var renders = 0;
      final writable = _Saver();
      await tester.pumpWidget(
        dialog(
          saver: writable,
          open: () async => Ok(
            ReportPicture.forTesting((_, _, _, _) async {
              renders++;
              return lightPng;
            }, () {}),
          ),
        ),
      );
      await waitForImage(tester);
      final image = preview(tester);
      final copy = copyButton;
      final semantics = tester.ensureSemantics();
      try {
        expect(find.bySemanticsLabel(l10n.reportShareCopy), findsOneWidget);
      } finally {
        semantics.dispose();
      }
      await tester.tap(copy);
      await tester.pump();
      expect(calls.map((call) => call.method), ['copyPng']);
      expect(calls.single.arguments, lightPng);
      expect(writable.saved, isNull);
      expect(renders, 1);
      expect(preview(tester), same(image));
      expect(find.text('已複製圖片'), reply == true ? findsOneWidget : findsNothing);
      if (message != null) expect(find.text(message), findsOneWidget);
    });
  }

  testWidgets('a share sheet closed during gallery permission never saves', (
    tester,
  ) async {
    final permission = Completer<String>();
    const channel = MethodChannel('qa/earthquake-gallery');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return call.method == 'request' ? permission.future : 'notDetermined';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(
      dialog(
        saver: IosImageSaver(channel: channel, isSupportedPlatform: true),
        open: () async =>
            Ok(ReportPicture.forTesting((_, _, _, _) async => lightPng, () {})),
      ),
    );
    await waitForImage(tester);
    await tapVisible(tester, save);
    await tester.pump();
    expect(calls, ['status', 'request']);
    await tester.pumpWidget(const SizedBox.shrink());
    permission.complete('granted');
    await tester.pump();
    expect(calls, ['status', 'request']);
  });
}
