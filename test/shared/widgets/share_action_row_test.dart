import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/shared/widgets/share_action_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _icons = [
  Icons.photo_camera_outlined,
  Icons.content_copy_outlined,
  Icons.download_outlined,
  Icons.share_outlined,
];

void main() {
  for (final brightness in Brightness.values) {
    for (final contrast in [ContrastStep.standard, ContrastStep.high]) {
      testWidgets(
        'one circular state layer per action, ${brightness.name} ${contrast.name}',
        (tester) async {
          final key = GlobalKey();
          final calls = <int>[];
          final theme = AppTheme.of(brightness, contrast: contrast);
          final actions = find.byType(ShareActionButton);
          Future<void> show({int? busy}) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: Center(
                    child: RepaintBoundary(
                      key: key,
                      child: SizedBox(
                        width: 380,
                        child: ShareActionRow(
                          actions: [
                            for (final (i, icon) in _icons.indexed)
                              ShareActionButton(
                                icon: icon,
                                label: 'Act $i',
                                accessibilityLabel: 'Share $i',
                                onPressed: busy == null
                                    ? () => calls.add(i)
                                    : null,
                                primary: i == 3,
                                progressLabel: busy == i ? 'Busy' : null,
                              ),
                          ],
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
            final center = tester.getCenter(find.byIcon(_icons[i])) - origin;
            final frame = await pixels();
            var changed = 0;
            for (var p = 0; p < frame.length; p++) {
              if (frame[p] == idle[p]) continue;
              final pixel = Offset(p % width + 0.5, p ~/ width + 0.5);
              // Allow one antialiased edge pixel. Compare the entire row,
              // including the external label and the other three cells.
              if ((pixel - center).distance > 29) {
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

          for (var i = 0; i < 4; i++) {
            final action = actions.at(i);
            final node = tester.getSemantics(action);
            expect(node.label, 'Share $i');
            expect(node.childrenCount, 0);
            expect(
              node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
              isTrue,
            );
            expect(node.rect.shortestSide, greaterThanOrEqualTo(48));
            final icon = find.byIcon(_icons[i]);
            final label = find.text('Act $i');
            for (final target in [icon, label]) {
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
            await mouse.moveTo(tester.getCenter(label));
            await tester.pumpAndSettle();
            await checkLayer(i);
            await mouse.removePointer();
            await tester.pumpAndSettle();
            expect(await pixels(), idle);
          }

          for (var i = 0; i < 4; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              tester.getSemantics(actions.at(i)).flagsCollection.isFocused,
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
            for (var i = 0; i < 4; i++) {
              final action = actions.at(i);
              final node = tester.getSemantics(action);
              expect(node.flagsCollection.isEnabled, ui.Tristate.isFalse);
              expect(
                node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
                isFalse,
              );
              expect(node.value, i == busy ? 'Busy' : '');
              expect(node.childrenCount, 0);
              await tester.tap(
                i == busy
                    ? find.byType(CircularProgressIndicator)
                    : find.byIcon(_icons[i]),
              );
              await tester.tap(find.text('Act $i'));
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
