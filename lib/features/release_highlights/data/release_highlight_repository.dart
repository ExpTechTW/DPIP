/// Loads the active version's highlight cards from the content package.
///
/// Each version's cards live as Dart source in `package:dpip_release_highlights`
/// (`lib/<version>/{normal,advanced}.dart`) — only the active version's files
/// are imported below. Older versions (e.g. `26.x`) stay in the package as an
/// archived reference and are never compiled into a build. When a new release
/// deck ships, replace these two imports with its folder; nothing else changes.
///
/// Content is authored as JSON at
/// `release_highlights/assets/<version>/…/cards.json` and compiled to Dart by
/// `tool/gen/release_highlights.py`.
library;

import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip_release_highlights/27.1/advanced.dart' as current_advanced;
import 'package:dpip_release_highlights/27.1/normal.dart' as current_normal;

/// Stateless loader that assembles [HighlightDeck]s from the current version's
/// Dart content.
class ReleaseHighlightRepositoryImpl implements ReleaseHighlightRepository {
  const ReleaseHighlightRepositoryImpl();

  @override
  HighlightDeck load(HighlightKind kind) => switch (kind) {
    HighlightKind.normal => HighlightDeck(
      kind: kind,
      title: current_normal.title,
      subtitle: current_normal.subtitle,
      cards: [
        for (final c in current_normal.cards) ReleaseHighlightCard.fromJson(c),
      ],
    ),
    HighlightKind.advanced => HighlightDeck(
      kind: kind,
      title: current_advanced.title,
      subtitle: current_advanced.subtitle,
      cards: [
        for (final c in current_advanced.cards)
          ReleaseHighlightCard.fromJson(c),
      ],
    ),
  };
}
