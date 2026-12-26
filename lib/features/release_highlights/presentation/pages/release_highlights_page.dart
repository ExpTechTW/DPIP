/// The version-highlights pages — full-page editorial Overview flow (shown
/// once automatically before Home after an update, and replayable any time
/// from More → Version Notes) plus a separated Technical Deep Dive page.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/release_highlights_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/release_highlights/domain/release_highlight.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/overview_cover_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/overview_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/tech_cover_slide.dart';
import 'package:dpip/features/release_highlights/presentation/widgets/highlight_slides/tech_slide.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-page multi-slide Overview of what changed in the current release cycle.
///
/// - When [interstitial] is `true` (route `/whats-new`), this runs once before
///   entering Home after an app update: system back steps to the previous page
///   rather than dismissing, and finishing marks [ReleaseHighlightsStore] seen
///   before entering [AppRoutes.home].
/// - When [interstitial] is `false` (route `/release-highlights`, opened from
///   More → Version Notes), the reader gets a normal back button and `Done`
///   pops back to Version Notes.
class ReleaseHighlightsPage extends StatelessWidget {
  const ReleaseHighlightsPage({super.key, this.interstitial = false});

  /// Whether this instance is the one-time post-update gate before Home.
  final bool interstitial;

  void _openDeepDive(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ReleaseHighlightsDeepDivePage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: interstitial
          ? null
          : AppBar(
              title: Text(l10n.releaseHighlightsTitle(AppBuild.cycle)),
              actions: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  child: TextButton.icon(
                    onPressed: () => _openDeepDive(context),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                    ),
                    icon: const Icon(Icons.code_outlined, size: 17),
                    label: Text(l10n.releaseHighlightsTabAdvanced),
                  ),
                ),
              ],
            ),
      body: _HighlightDeckPager(
        kind: HighlightKind.normal,
        interstitial: interstitial,
        onOpenDeepDive: () => _openDeepDive(context),
      ),
    );
  }
}

/// Dedicated engineering deep-dive page — completely separate from the visual
/// Overview flow so technical specifications, file paths, and metrics have
/// their own full-page reading experience.
class ReleaseHighlightsDeepDivePage extends StatelessWidget {
  const ReleaseHighlightsDeepDivePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.releaseHighlightsTabAdvanced)),
      body: const _HighlightDeckPager(kind: HighlightKind.advanced),
    );
  }
}

class _HighlightDeckPager extends StatefulWidget {
  const _HighlightDeckPager({
    required this.kind,
    this.interstitial = false,
    this.onOpenDeepDive,
  });

  final HighlightKind kind;
  final bool interstitial;
  final VoidCallback? onOpenDeepDive;

  @override
  State<_HighlightDeckPager> createState() => _HighlightDeckPagerState();
}

class _HighlightDeckPagerState extends State<_HighlightDeckPager> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (!_controller.hasClients) return;
    _controller.animateToPage(
      page,
      duration: AppMotion.medium,
      curve: Curves.easeInOutCubicEmphasized,
    );
  }

  Future<void> _complete() async {
    if (!widget.interstitial) {
      await Navigator.of(context).maybePop();
      return;
    }
    try {
      await context.read<ReleaseHighlightsStore>().markSeen();
    } on ProviderNotFoundException {
      // Widget tests may pump the page without a ReleaseHighlightsStore.
    }
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.goNamed(AppRoutes.home);
    } else {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deck = context.read<ReleaseHighlightRepository>().load(widget.kind);
    if (deck.cards.isEmpty) {
      return SafeArea(
        child: Center(
          child: _EmptyDeck(
            message: l10n.releaseHighlightsEmpty,
            actionLabel: widget.interstitial ? l10n.onboardingStart : null,
            onAction: widget.interstitial ? _complete : null,
          ),
        ),
      );
    }

    final totalPages = deck.cards.length + 1;
    final safeIndex = _index.clamp(0, totalPages - 1);
    final isNormal = widget.kind == HighlightKind.normal;

    final body = Column(
      children: [
        if (widget.interstitial)
          _InterstitialHeader(
            title: l10n.releaseHighlightsTitle(AppBuild.cycle),
            deepDiveLabel: l10n.releaseHighlightsTabAdvanced,
            onOpenDeepDive: widget.onOpenDeepDive,
          ),
        _ProgressStrip(count: totalPages, index: safeIndex),
        Expanded(
          child: PageView.builder(
            controller: _controller,
            itemCount: totalPages,
            onPageChanged: (page) => setState(() => _index = page),
            itemBuilder: (context, page) {
              if (page == 0) {
                return isNormal
                    ? ReleaseHighlightCoverSlide(
                        deck: deck,
                        badgeLabel: l10n.releaseHighlightsTabNormal,
                        onSelectCard: (cardIndex) => _goTo(cardIndex + 1),
                      )
                    : ReleaseHighlightTechCoverSlide(
                        deck: deck,
                        badgeLabel: l10n.releaseHighlightsTabAdvanced,
                        onSelectCard: (cardIndex) => _goTo(cardIndex + 1),
                      );
              }
              final card = deck.cards[page - 1];
              if (!isNormal) {
                return ReleaseHighlightTechSlide(
                  card: card,
                  step: page,
                  totalSteps: deck.cards.length,
                );
              }
              final isLastCard = page == deck.cards.length;
              return ReleaseHighlightOverviewSlide(
                card: card,
                step: page,
                totalSteps: deck.cards.length,
                deepDiveLabel: isLastCard
                    ? l10n.releaseHighlightsTabAdvanced
                    : null,
                onOpenDeepDive: isLastCard ? widget.onOpenDeepDive : null,
              );
            },
          ),
        ),
        _DeckNavBar(
          index: safeIndex,
          totalPages: totalPages,
          finalLabel: widget.interstitial
              ? l10n.onboardingStart
              : l10n.releaseHighlightsDone,
          onPrevious: safeIndex > 0 ? () => _goTo(safeIndex - 1) : null,
          onNext: safeIndex < totalPages - 1
              ? () => _goTo(safeIndex + 1)
              : _complete,
        ),
      ],
    );

    if (!widget.interstitial) return body;

    return PopScope(
      // One-time update walkthrough: back steps to the previous page rather
      // than skipping half-way; completing on the final page enters Home.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && safeIndex > 0) _goTo(safeIndex - 1);
      },
      child: body,
    );
  }
}

/// Top bar used only during the one-time full-screen interstitial before Home:
/// no back arrow, just the release title and optional deep-dive entry.
class _InterstitialHeader extends StatelessWidget {
  const _InterstitialHeader({
    required this.title,
    required this.deepDiveLabel,
    this.onOpenDeepDive,
  });

  final String title;
  final String deepDiveLabel;
  final VoidCallback? onOpenDeepDive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        topInset + AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (onOpenDeepDive != null)
            TextButton.icon(
              onPressed: onOpenDeepDive,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              icon: const Icon(Icons.code_outlined, size: 17),
              label: Text(deepDiveLabel),
            ),
        ],
      ),
    );
  }
}

/// Segmented progress track showing how far through the pages the reader is.
class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.sm,
        AppSpacing.xl,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: Curves.easeOut,
                height: 3.5,
                decoration: BoxDecoration(
                  color: i <= index
                      ? colors.primary
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (i < count - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

/// Bottom Previous / page-counter / Next (or Done / Get started) bar.
class _DeckNavBar extends StatelessWidget {
  const _DeckNavBar({
    required this.index,
    required this.totalPages,
    required this.finalLabel,
    required this.onPrevious,
    required this.onNext,
  });

  final int index;
  final int totalPages;
  final String finalLabel;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final isLast = index >= totalPages - 1;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.26 : 0.40,
            ),
            width: 0.8,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.md + bottomInset,
        ),
        child: Row(
          children: [
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: onPrevious,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 2,
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: Text(
                    l10n.releaseHighlightsPrev,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                '${index + 1} / $totalPages',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.icon(
                  onPressed: onNext,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md + 2,
                      vertical: AppSpacing.sm + 2,
                    ),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: Icon(
                    isLast ? Icons.check : Icons.arrow_forward,
                    size: 18,
                  ),
                  label: Text(
                    isLast ? finalLabel : l10n.releaseHighlightsNext,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDeck extends StatelessWidget {
  const _EmptyDeck({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 48, color: colors.onSurfaceVariant),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
