import 'package:dpip/app/theme/app_gold.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/features/more/presentation/widgets/hero/hero_card_row.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The page's primary call to action.
///
/// DPIP carries no ads, so this is the only thing on the page actually asking
/// the user for something. It is painted in [AppGold] — the one colour in the
/// app from outside the [ColorScheme], because a card tinted from the same seed
/// as everything else reads as another menu row, whatever weight it is given.
/// Gold is what makes it read as *paid*.
///
/// It shares the row construction of the small cards above it — badge, label,
/// trailing arrow — so the right column reads as one aligned stack; the
/// ranking is carried by the gold alone, rendered flat: a warm champagne
/// fill, a hairline along the edge, and a filled badge holding the most
/// saturated step.
class SupportCallout extends StatelessWidget {
  const SupportCallout({super.key});

  /// The hairline's alpha, formerly sampled from a repeating controller that
  /// nothing listened to — no `AnimatedBuilder`, no listener, no `setState`.
  /// The controller pumped frames for as long as this page was mounted and the
  /// border never animated once: `build` read `.value` at whatever phase the
  /// sine happened to be in, so a cold first build drew the 0.55 lower bound
  /// and every later rebuild (theme, locale, an unread-count change) froze an
  /// arbitrary brighter edge until the next one. 0.55 is the resting value
  /// that was, and the only one the card reliably showed.
  static const double _edgeAlpha = 0.55;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gold = AppGold.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gold.fill,
        borderRadius: AppRadius.large,
        border: Border.all(color: gold.edge.withValues(alpha: _edgeAlpha)),
        // No gradient: the card sits on the same tonal plane as its two
        // neighbours, and the ranking is carried by the gold colour alone —
        // the badge is what reads as paid, not the sheen.
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.large,
          onTap: () => context.pushNamed(AppRoutes.sponsor),
          child: HeroCardRow(
            // Filled, not outlined: the one active affordance on a page
            // whose every other row is an outlined icon.
            badge: HeroCardBadge(
              icon: Icons.favorite,
              fill: gold.badge,
              ink: gold.onBadge,
            ),
            label: l10n.sponsorTitle,
            ink: gold.ink,
            arrow: Icons.chevron_right,
            arrowColor: gold.ink.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
