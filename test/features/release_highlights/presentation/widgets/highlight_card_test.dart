/// Highlight slides render overview visual heroes, cover grids, and deep-dive
/// technical specs cleanly without dropping fields or throwing on unknown icons.
library;

import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/overview_cover_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/overview_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/tech_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_visuals.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('known icon names resolve and unknown ones fall back safely', () {
    expect(highlightIcon('bolt'), Icons.bolt_outlined);
    expect(
      highlightIcon('notifications_active'),
      Icons.notifications_active_outlined,
    );
    expect(highlightIcon('not-a-real-icon'), Icons.question_mark_outlined);
  });

  test('every 27.1 overview card id has a bespoke visual hero', () {
    const ids = [
      'live_eew',
      'home_weather_ui',
      'events_v2',
      'report_share',
      'map_timeline',
      'ai_seismometer',
      'location_resilience',
      'efficiency',
    ];
    for (final id in ids) {
      final card = ReleaseHighlightCard(
        id: id,
        icon: 'bolt',
        title: const {'en': 'Title'},
      );
      expect(
        buildHighlightVisual(card: card, localeTag: 'en'),
        isNotNull,
        reason: '$id should have a visual hero',
      );
    }
    expect(
      buildHighlightVisual(
        card: const ReleaseHighlightCard(
          id: 'unknown-id',
          icon: 'bolt',
          title: {'en': 'Other'},
        ),
        localeTag: 'en',
      ),
      isNull,
    );
  });

  testWidgets('overview cover renders grid and jumps when a topic is tapped', (
    tester,
  ) async {
    int? selected;
    const deck = HighlightDeck(
      kind: HighlightKind.normal,
      title: {'en': "What's new in 27.1"},
      subtitle: {'en': 'Eight visual upgrades.'},
      cards: [
        ReleaseHighlightCard(
          id: 'live_eew',
          icon: 'notifications_active',
          title: {'en': 'Live alerts'},
        ),
        ReleaseHighlightCard(
          id: 'map_timeline',
          icon: 'timeline',
          title: {'en': 'Offline timeline'},
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ReleaseHighlightCoverSlide(
            deck: deck,
            badgeLabel: 'For users',
            onSelectCard: (index) => selected = index,
          ),
        ),
      ),
    );

    expect(find.text("What's new in 27.1"), findsOneWidget);
    expect(find.text('26.4 → 27.1'), findsOneWidget);
    expect(find.text('Live alerts'), findsOneWidget);
    expect(find.text('Offline timeline'), findsOneWidget);

    await tester.tap(find.text('Offline timeline'));
    await tester.pump();
    expect(selected, 1);
  });

  testWidgets('overview slide renders bespoke visual, punchline, and chips', (
    tester,
  ) async {
    var openedDeepDive = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ReleaseHighlightOverviewSlide(
            step: 8,
            totalSteps: 8,
            deepDiveLabel: 'Deep dive',
            onOpenDeepDive: () => openedDeepDive = true,
            card: const ReleaseHighlightCard(
              id: 'efficiency',
              icon: 'battery_saver',
              title: {'en': 'Half the streams'},
              headline: {'en': 'One shared SSE stream'},
              body: {'en': 'Upgraded to Flutter 3.50.3.'},
              highlights: [
                {'en': 'Cooler shaders'},
              ],
              stats: [
                HighlightStat(
                  value: {'en': '2 → 1'},
                  label: {'en': 'Live SSE streams'},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('08 / 08'), findsOneWidget);
    expect(find.text('Half the streams'), findsOneWidget);
    expect(find.text('One shared SSE stream'), findsOneWidget);
    expect(find.text('Live SSE streams'), findsOneWidget);
    expect(find.text('2 → 1'), findsOneWidget);
    expect(find.text('Cooler shaders'), findsOneWidget);

    await tester.tap(find.text('Deep dive'));
    await tester.pump();
    expect(openedDeepDive, isTrue);
  });

  testWidgets('technical deep-dive slide shows details and verifiable stats', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        home: Scaffold(
          body: ReleaseHighlightTechSlide(
            step: 2,
            totalSteps: 4,
            card: ReleaseHighlightCard(
              id: 'cache',
              icon: 'query_stats',
              title: {'en': 'Cache'},
              body: {'en': 'Tiles stay on disk.'},
              details: [
                HighlightDetail(key: {'en': 'Store'}, value: {'en': 'SQLite'}),
                HighlightDetail(key: {'en': 'Budget'}, value: {'en': '48 MB'}),
              ],
              stats: [
                HighlightStat(value: {'en': '350'}, label: {'en': 'MiB'}),
                HighlightStat(value: {'en': '12'}, label: {'en': 'frames'}),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('02 / 04'), findsOneWidget);
    expect(find.text('Tiles stay on disk.'), findsOneWidget);
    expect(find.text('SQLite'), findsOneWidget);
    expect(find.text('48 MB'), findsOneWidget);
    expect(find.text('350'), findsOneWidget);
    expect(find.text('MiB'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('frames'), findsOneWidget);
    expect(find.byIcon(Icons.query_stats_outlined), findsOneWidget);
  });
}
