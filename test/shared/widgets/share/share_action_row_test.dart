import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/share/share_action_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _icons = [
  Icons.content_copy_rounded,
  Icons.share_rounded,
  Icons.download_rounded,
];

void main() {
  for (final change in ['replace', 'unmount', 'rotate', 'disable']) {
    testWidgets('deferred menu action expires on $change', (tester) async {
      final calls = <ShareAction>[];
      final navigator = GlobalKey<NavigatorState>();
      Widget app({bool enabled = true}) => MaterialApp(
        navigatorKey: navigator,
        locale: kHomeLocale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: Scaffold(
          body: Center(
            child: ShareActionRow(
              offerInstagram: true,
              onAction: enabled ? (action, _) => calls.add(action) : null,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MenuItemButton).last);
      await tester.pump();
      expect(calls, isEmpty);
      switch (change) {
        case 'replace':
          navigator.currentState!.pushReplacement<void, void>(
            MaterialPageRoute(builder: (_) => const SizedBox.shrink()),
          );
        case 'unmount':
          await tester.pumpWidget(const SizedBox.shrink());
        case 'rotate':
          tester.view.physicalSize = const Size(600, 800);
          addTearDown(tester.view.resetPhysicalSize);
        case 'disable':
          await tester.pumpWidget(app(enabled: false));
      }
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  for (final menu in [false, true]) {
    testWidgets('collapsed anchor rejects sharing and recovers (menu $menu)', (
      tester,
    ) async {
      final calls = <ShareAction>[];
      Widget app(double scale) => MaterialApp(
        locale: kHomeLocale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: Scaffold(
          body: Center(
            child: Transform.scale(
              scale: scale,
              child: ShareActionRow(
                offerInstagram: menu,
                onAction: (action, _) => calls.add(action),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(0));
      await tester.pumpAndSettle();
      final button = find.byType(FilledButton);
      tester.widget<FilledButton>(button).onPressed!();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.byType(MenuItemButton), findsNothing);
      await tester.pumpWidget(app(1));
      await tester.tap(button);
      await tester.pumpAndSettle();
      if (menu) {
        await tester.tap(find.byType(MenuItemButton).last);
        await tester.pumpAndSettle();
      }
      expect(calls, [ShareAction.share]);
    });
  }

  testWidgets('localized and RTL methods stay reachable with 250% text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 300);
    tester.view.padding = const FakeViewPadding(
      left: 12,
      top: 24,
      right: 8,
      bottom: 16,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final calls = <ShareAction>[];
    for (final locale in appSupportedLocales) {
      final strings = lookupAppLocalizations(locale);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: appSupportedLocales,
            home: Scaffold(
              body: SafeArea(
                child: Directionality(
                  textDirection: direction,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ShareActionRow(
                      offerInstagram: true,
                      onAction: (action, _) => calls.add(action),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final primary = find.byType(FilledButton);
        final buttons = [
          find.byType(IconButton).first,
          primary,
          find.byType(IconButton).last,
        ];
        List<Rect> bounds() => buttons.map((f) => tester.getRect(f)).toList();
        final before = bounds();
        expect(
          before.first.center.dx < before.last.center.dx,
          direction == TextDirection.ltr,
        );
        await tester.tap(primary);
        await tester.pumpAndSettle();
        expect(bounds(), before);
        for (final (label, semantics) in [
          (
            strings.reportShareInstagram,
            strings.reportShareInstagramAccessibility,
          ),
          (strings.reportShareOtherMethods, strings.reportShareOtherMethods),
        ]) {
          final item = find.widgetWithText(MenuItemButton, label);
          final node = tester.getSemantics(item).getSemanticsData();
          expect(node.label, semantics);
          expect(node.hasAction(ui.SemanticsAction.tap), isTrue);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          expect(paragraph.didExceedMaxLines, isFalse);
          final element = tester.element(item);
          final position = Scrollable.of(element).position;
          for (final alignment in [0.0, 1.0]) {
            await position.ensureVisible(
              element.findRenderObject()!,
              alignment: alignment,
            );
            await tester.pump();
            final rect = tester.getRect(item);
            expect(rect.left, greaterThanOrEqualTo(12));
            expect(rect.right, lessThanOrEqualTo(312));
            if (alignment == 0) {
              expect(rect.top, greaterThanOrEqualTo(24));
            } else {
              expect(rect.bottom, lessThanOrEqualTo(before[1].top));
            }
          }
          await position.ensureVisible(
            element.findRenderObject()!,
            alignment: 0.5,
          );
          await tester.pump();
          expect(item.hitTestable(), findsOneWidget);
        }
        await tester.tap(primary);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton), findsNothing);
        expect(bounds(), before);
        expect(calls, isEmpty);
        expect(tester.takeException(), isNull, reason: '$locale $direction');
      }
    }
  });

  for (final brightness in Brightness.values) {
    for (final contrast in [ContrastStep.standard, ContrastStep.high]) {
      testWidgets(
        'one contained state layer per action, ${brightness.name} ${contrast.name}',
        (tester) async {
          final key = GlobalKey();
          final calls = <int>[];
          final theme = AppTheme.of(brightness, contrast: contrast);
          final actions = [
            find.byType(IconButton).first,
            find.byType(FilledButton),
            find.byType(IconButton).last,
          ];
          final strings = lookupAppLocalizations(kHomeLocale);
          final labels = [
            strings.reportShareCopy,
            strings.reportShareSend,
            strings.reportShareSave,
          ];
          Future<void> show({int? busy}) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                locale: kHomeLocale,
                localizationsDelegates: appLocalizationsDelegates,
                supportedLocales: appSupportedLocales,
                home: Scaffold(
                  body: Center(
                    child: RepaintBoundary(
                      key: key,
                      child: SizedBox(
                        width: 380,
                        child: ShareActionRow(
                          offerInstagram: false,
                          busy: busy == null ? null : ShareAction.values[busy],
                          onAction: (action, origin) => calls.add(action.index),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
          }

          await show();
          final row = find.byKey(key);
          final origin = tester.getTopLeft(row);
          final width = tester.getSize(row).width.toInt();
          Future<Uint32List> pixels() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(row);
            final image = boundary.toImageSync();
            try {
              final bytes = await tester.runAsync(image.toByteData);
              return bytes!.buffer.asUint32List();
            } finally {
              image.dispose();
            }
          }

          final idle = await pixels();
          Future<void> checkLayer(int i) async {
            final rect = tester.getRect(actions[i]).shift(-origin);
            final shape = RRect.fromRectAndRadius(
              rect.inflate(1),
              Radius.circular(rect.height / 2 + 1),
            );
            final frame = await pixels();
            var changed = 0;
            for (var p = 0; p < frame.length; p++) {
              if (frame[p] == idle[p]) continue;
              final pixel = Offset(p % width + 0.5, p ~/ width + 0.5);
              // Check the full row outside the circle or Share stadium,
              // allowing one antialiased edge pixel.
              if (!shape.contains(pixel)) {
                fail('Action $i leaked ink at $pixel');
              }
              changed++;
            }
            expect(
              changed,
              greaterThan(1000),
              reason: 'Missing state layer on action $i',
            );
          }

          for (var i = 0; i < 3; i++) {
            final action = actions[i];
            final node = tester.getSemantics(action);
            expect(node.label, labels[i]);
            expect(node.childrenCount, 0);
            expect(
              node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
              isTrue,
            );
            expect(node.rect.shortestSide, greaterThanOrEqualTo(48));
            final icon = find.byIcon(_icons[i]);
            final label = find.text(strings.reportShareSend);
            for (final target in [icon, if (i == 1) label]) {
              final press = await tester.startGesture(tester.getCenter(target));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 650));
              await checkLayer(i);
              expect(calls, isEmpty);
              await press.up();
              await tester.pumpAndSettle();
              expect(calls, [i]);
              calls.clear();
              expect(await pixels(), idle);

              final cancel = await tester.startGesture(
                tester.getCenter(target),
              );
              await tester.pump(const Duration(milliseconds: 150));
              await cancel.cancel();
              await tester.pumpAndSettle();
              expect(calls, isEmpty);
              expect(await pixels(), idle);
            }
            final mouse = await tester.createGesture(
              kind: PointerDeviceKind.mouse,
            );
            await mouse.addPointer(location: Offset.zero);
            await mouse.moveTo(tester.getCenter(i == 1 ? label : icon));
            await tester.pumpAndSettle();
            await checkLayer(i);
            await mouse.removePointer();
            await tester.pumpAndSettle();
            expect(await pixels(), idle);
          }

          for (var i = 0; i < 3; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              tester.getSemantics(actions[i]).flagsCollection.isFocused,
              ui.Tristate.isTrue,
            );
            await checkLayer(i);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(calls, [i]);
            calls.clear();
          }

          for (var busy = 0; busy < 4; busy++) {
            await show(busy: busy);
            for (var i = 0; i < 3; i++) {
              final action = actions[i];
              final node = tester.getSemantics(action);
              expect(node.flagsCollection.isEnabled, ui.Tristate.isFalse);
              expect(
                node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
                isFalse,
              );
              final pending = i == (busy == 3 ? 1 : busy);
              expect(node.value, pending ? strings.reportShareExporting : '');
              expect(node.childrenCount, 0);
              await tester.tap(
                pending
                    ? find.byType(CircularProgressIndicator)
                    : find.byIcon(_icons[i]),
              );
              if (i == 1) await tester.tap(find.text(strings.reportShareSend));
            }
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pump();
            expect(calls, isEmpty);
          }
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.android,
        }),
      );
    }
  }
}
