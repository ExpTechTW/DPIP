/// The update prompt's sheet on its own: that it fits every locale on a small
/// phone, that each way out is a real, labelled, full-width tap target, and
/// that it reads correctly in both themes and to a screen reader.
library;

import 'package:dpip/app/theme/app_theme.dart';
import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/changelog/presentation/widgets/update_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<List<UpdateAction?>> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  InstallSource source = InstallSource.appStore,
  String? version = 'v26.5',
  String? currentVersion = 'v26.4',
  double width = 360,
  double height = 760,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final results = <UpdateAction?>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(brightness),
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => results.add(
                await showUpdateSheet(
                  context,
                  source: source,
                  version: version,
                  currentVersion: currentVersion,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Every locale, on a 320 dp phone with the text scaled up: the labels that
  // run longest (Filipino, Thai, Vietnamese) must wrap, never overflow.
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('fits a small phone with large text in $locale', (
      tester,
    ) async {
      await _pump(
        tester,
        locale: locale,
        width: 320,
        height: 640,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(UpdateSheet), findsOneWidget);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('meets tap-target, label and contrast guidelines, '
        '${brightness.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, brightness: brightness);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  testWidgets('each way out is a full-width row of its own', (tester) async {
    await _pump(tester);
    final update = tester.getRect(
      find.widgetWithText(FilledButton, 'Update now'),
    );
    final changes = tester.getRect(
      find.widgetWithText(OutlinedButton, 'View changes'),
    );
    final skip = tester.getRect(
      find.widgetWithText(TextButton, 'Skip this one'),
    );
    expect(changes.top, greaterThanOrEqualTo(update.bottom));
    expect(skip.top, greaterThanOrEqualTo(changes.bottom));
    for (final rect in [update, changes, skip]) {
      expect(rect.width, update.width);
      expect(rect.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('names the version change and where it comes from', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.text('Version v26.5 is out.'), findsOneWidget);
    expect(find.text('App Store'), findsOneWidget);
    expect(find.bySemanticsLabel('From v26.4 to v26.5'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Update available'),
      findsOneWidget,
      reason: 'the title is announced as a header',
    );
    semantics.dispose();
  });

  testWidgets('a store that names no version says so instead', (tester) async {
    await _pump(tester, source: InstallSource.playStore, version: null);
    expect(
      find.text('A new update is available in the store.'),
      findsOneWidget,
    );
    expect(find.text('Play Store'), findsOneWidget);
    expect(find.textContaining('v26'), findsNothing);
  });

  testWidgets('a sideload downloads from GitHub', (tester) async {
    await _pump(tester, source: InstallSource.github);
    expect(find.widgetWithText(FilledButton, 'Download'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
  });

  for (final (label, action) in [
    ('Update now', UpdateAction.update),
    ('View changes', UpdateAction.changelog),
    ('Skip this one', UpdateAction.skip),
  ]) {
    testWidgets('"$label" ends the prompt with ${action.name}', (tester) async {
      final results = await _pump(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(results, [action]);
      expect(find.byType(UpdateSheet), findsNothing);
    });
  }

  testWidgets('a swipe or a tap outside ends it with nothing', (tester) async {
    final results = await _pump(tester);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}
