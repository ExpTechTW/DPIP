/// Release-highlight repository: the active version's Dart content decodes
/// into valid decks — the data the app actually ships.
library;

import 'package:dpip/features/release_highlights/data/release_highlight_repository.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/highlight_slide_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const repo = ReleaseHighlightRepositoryImpl();

  const shippedLocaleTags = {
    'zh_Hant',
    'zh_Hans',
    'en',
    'ja',
    'ko',
    'th',
    'vi',
    'id',
    'fil',
  };

  for (final kind in HighlightKind.values) {
    final name = kind.name;
    group('$name deck', () {
      final deck = repo.load(kind);

      test('has a title and subtitle in every shipped locale', () {
        for (final t in shippedLocaleTags) {
          expect(deck.title[t], isNotNull, reason: 'title[$t]');
          expect(deck.subtitle[t], isNotNull, reason: 'subtitle[$t]');
        }
      });

      test('every card has an id, mapped icon, and all shipped locales', () {
        expect(deck.cards, isNotEmpty);

        for (final card in deck.cards) {
          expect(card.id, isNotEmpty);
          expect(card.icon, isNotEmpty);
          expect(
            highlightIcon(card.icon),
            isNot(Icons.question_mark_outlined),
            reason: '${card.id} icon "${card.icon}" must map to a real glyph',
          );
          for (final t in shippedLocaleTags) {
            expect(
              card.title[t],
              isNotEmpty,
              reason: '${card.id}.title[$t] missing',
            );
            if (card.body != null) {
              expect(
                card.body![t],
                isNotEmpty,
                reason: '${card.id}.body[$t] missing',
              );
            }
          }
        }
      });

      test('technical cards carry at least one detail row, others none', () {
        for (final card in deck.cards) {
          expect(
            card.isTechnical,
            card.details.isNotEmpty,
            reason: '${card.id} isTechnical vs details: ${card.details.length}',
          );
        }
      });
    });
  }

  test('ships only implementation-backed 27.1 user highlights', () {
    final deck = repo.load(HighlightKind.normal);

    expect(
      deck.cards.map((card) => card.id),
      orderedEquals([
        'live_eew',
        'home_weather_ui',
        'events_v2',
        'report_share',
        'map_timeline',
        'ai_seismometer',
        'location_resilience',
        'efficiency',
      ]),
    );
  });

  test('ships only implementation-backed 27.1 technical highlights', () {
    final deck = repo.load(HighlightKind.advanced);

    expect(
      deck.cards.map((card) => card.id),
      orderedEquals([
        'live_activity_update',
        'sse_mux',
        'rust_report_renderer',
        'weather_sky_pipeline',
        'seismometer_fft',
        'track_timeline_ai',
        'region_failover_map',
      ]),
    );

    final sseMux = deck.cards.singleWhere((card) => card.id == 'sse_mux');
    expect(sseMux.body!['en'], contains('core/network/sse_mux.dart'));
  });
}
