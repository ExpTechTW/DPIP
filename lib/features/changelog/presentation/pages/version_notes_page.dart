/// This build's own release note.
///
/// The version card on More leads here instead of the full changelog: a user
/// who taps "what changed in *this* build" wants one answer, not thirty
/// entries with an accordion full of context. The page fetches the same
/// releases list, finds the entry whose tag or name matches the running
/// label, and shows just that body with the type colour of the build — green
/// for a release, orange for a snapshot, the same pairing the badge on the
/// card carries.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/domain/update_check.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_contributors.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_note_markdown.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/async/async_view.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// One release note — the one that names this build.
class VersionNotesPage extends StatelessWidget {
  const VersionNotesPage({super.key});

  static const Color _stableColor = Color(0xFF2E7D32);
  static const Color _snapshotColor = Color(0xFFEF6C00);

  /// Whether a release answers for the running [label]. Mirrors the changelog
  /// page's match (tag or name, `v` stripped) so both pages agree on which
  /// entry is "current" without sharing state.
  static bool _isCurrent(ReleaseNote note, String label) {
    final tag = note.tagName.replaceFirst(_vPrefix, '');
    final name = note.name.replaceFirst(_vPrefix, '');
    return tag == label || name == label;
  }

  /// Compiled once — `_isCurrent` runs per fetched note on every build, and
  /// every inline `RegExp(...)` compiles a fresh pattern.
  static final RegExp _vPrefix = RegExp(r'^v');

  /// A release label is a plain `major.minor`; compiled once for the same
  /// reason as [_vPrefix].
  static final RegExp _releaseLabel = RegExp(r'^\d+\.\d+$');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = context.read<ChangelogRepository>();
    final label = AppBuild.label;
    final stable = _releaseLabel.hasMatch(label);
    final typeColor = stable ? _stableColor : _snapshotColor;
    final refresh = RefreshSignal();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreVersionNotes)),
      body: AsyncView<List<ReleaseNote>>(
        future: () => repo.releases(page: 1),
        refreshSignal: refresh,
        isEmpty: (notes) => notes.isEmpty,
        empty: (_) => EmptyView(
          icon: Icons.history_outlined,
          message: l10n.moreVersionNotesEmpty,
        ),
        builder: (context, notes) {
          // A build no published release names (a local/dev label, or a
          // snapshot newer than the fetched page) falls back to the newest
          // note — same rule the version card's avatars use, so the page is
          // never bare once any note has been fetched.
          final note =
              notes.where((n) => _isCurrent(n, label)).firstOrNull ??
              (notes.isEmpty
                  ? null
                  : notes.reduce(
                      (a, b) => a.publishedAt.isAfter(b.publishedAt) ? a : b,
                    ));
          if (note == null) {
            return EmptyView(
              icon: Icons.question_mark_outlined,
              message: l10n.moreVersionNotesEmpty,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => refresh.fire(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                // The version's own story, one level further in: the cycle's
                // key highlights, named for the cycle (e.g. 26.x 重點整理)
                // rather than this build. Sits right under the app bar so the
                // reader finds the summary first, before this build's note.
                _HighlightsEntry(cycle: AppBuild.cycle),
                const SizedBox(height: AppSpacing.md),
                _Header(note: note, isStable: stable),
                const SizedBox(height: AppSpacing.md),
                _Body(
                  body: note.body.isEmpty
                      ? l10n.changelogBodyEmpty
                      : localizedReleaseBody(
                          note.body,
                          Localizations.localeOf(context).toLanguageTag(),
                        ),
                  accent: typeColor,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The type chip, name, label and date — what the release calls itself and
/// when it went out.
class _Header extends StatelessWidget {
  const _Header({required this.note, required this.isStable});

  final ReleaseNote note;
  final bool isStable;

  static const Color _stableColor = Color(0xFF2E7D32);
  static const Color _snapshotColor = Color(0xFFEF6C00);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final typeColor = isStable ? _stableColor : _snapshotColor;
    final title = note.name.isEmpty ? note.tagName : note.name;
    final date = DateFormat.yMMMd(
      intlDateLocale(Localizations.localeOf(context)),
    ).format(note.publishedAt.toLocal());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Same pairing as the changelog card: the name and its type badge sit
        // together on one line, badge hugging the text — a tinted wash with a
        // hairline of the same hue, not a solid fill.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // The same type icon the changelog card leads with: a flask for a
            // snapshot, a verified badge for a release.
            Icon(
              isStable ? Icons.verified_outlined : Icons.science_outlined,
              size: 22,
              color: typeColor,
            ),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                letterSpacing: -0.3,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: typeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: typeColor.withValues(alpha: 0.45)),
              ),
              child: Text(
                isStable
                    ? l10n.changelogTypeStable
                    : l10n.changelogTypePrerelease,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: typeColor,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          date,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Entry card to the train's key-highlights deck (release highlights), one
/// level further in from this build's own note. Label carries the train
/// number so the reader sees where the note they just read fits.
class _HighlightsEntry extends StatelessWidget {
  const _HighlightsEntry({required this.cycle});

  final String cycle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.primaryContainer.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(color: colors.primary.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.pushNamed(AppRoutes.releaseHighlights),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primary.withValues(alpha: 0.14),
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: 22,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.releaseHighlightsTitle(cycle),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.moreVersionNotesHighlightsSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// The release note body, rendered like the changelog's expanded tile so a
/// user sees the same typography in both places, with the contributor strip
/// below.
class _Body extends StatelessWidget {
  const _Body({required this.body, required this.accent});

  final String body;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.medium,
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: MarkdownBody(
                data: body,
                selectable: true,
                styleSheet: releaseNoteStyleSheet(theme, colors, accent),
                softLineBreak: true,
                // Without this the platform tags become Image.network — a
                // fetch, for a decoration, on a page read when the network is
                // what failed.
                imageBuilder: platformTagIcon,
                builders: releaseNoteBuilders(colors),
                onTapLink: (text, href, title) => _openLink(href),
              ),
            ),
            if (contributorsFromBody(body).isNotEmpty) ...[
              Divider(
                height: 1,
                thickness: 1,
                color: colors.outlineVariant.withValues(alpha: 0.55),
              ),
              ContributorStrip(body: body),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openLink(String? href) async {
    if (href == null || href.isEmpty) return;
    final uri = Uri.tryParse(href);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'version notes link failed: $href');
    }
  }
}
