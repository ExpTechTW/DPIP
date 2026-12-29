/// The event map's heading says why there is no area when there is none, and
/// its sheet holds what it is handed under the grip, following the hand-off.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_event_banner.dart';
import 'package:dpip/shared/map/map_event_handoff.dart';
import 'package:dpip/shared/map/map_event_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

late AppLocalizations _l10n;

MapEventFocus _focus({bool loading = false, bool failed = false}) {
  final focus = MapEventFocus(
    id: 1800000001,
    regionCode: '100',
    title: 'Heavy rain advisory',
    subtitle: 'Taipei City',
    icon: Icons.warning_amber_outlined,
    loading: loading,
  );
  return failed ? focus.withFailure() : focus;
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    _l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the heading', () {
    testWidgets('an area on its way reads loading', (tester) async {
      await _pump(tester, MapEventBanner(focus: _focus(loading: true)));
      expect(find.text('Heavy rain advisory'), findsOneWidget);
      expect(find.text(_l10n.commonLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('a failed area says so instead of the subtitle', (
      tester,
    ) async {
      await _pump(tester, MapEventBanner(focus: _focus(failed: true)));
      expect(find.text(_l10n.mapEventAreaFailed), findsOneWidget);
      expect(find.text('Taipei City'), findsNothing);
    });

    testWidgets('a card with no area says so', (tester) async {
      await _pump(tester, MapEventBanner(focus: _focus().withArea()));
      expect(find.text(_l10n.mapEventNoArea), findsOneWidget);
    });

    testWidgets('a drawn area leaves the subtitle', (tester) async {
      await _pump(
        tester,
        MapEventBanner(focus: _focus().withArea(townCodes: const [100])),
      );
      expect(find.text('Taipei City'), findsOneWidget);
      expect(find.text(_l10n.mapEventNoArea), findsNothing);
    });
  });

  testWidgets('the sheet rebuilds its body as the focus resolves', (
    tester,
  ) async {
    final handoff = MapEventHandoff();
    final request = handoff.show(_focus(loading: true));
    await _pump(
      tester,
      Stack(
        children: [
          MapEventSheet(
            handoff: handoff,
            body: (_, focus) =>
                Text(focus.loading ? 'body loading' : 'body ready'),
          ),
        ],
      ),
    );
    expect(find.text('body loading'), findsOneWidget);

    handoff.resolve(
      _focus(loading: true).withArea(townCodes: const [100]),
      request: request,
    );
    await tester.pump();
    expect(find.text('body ready'), findsOneWidget);
  });
}
