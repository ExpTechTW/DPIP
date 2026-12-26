/// One release in the changelog's timeline: its header, the notes it opens
/// onto, and the contributors and GitHub link at its foot.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/domain/update_check.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_contributors.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_note_markdown.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/open_external_link.dart';
import 'package:dpip/shared/widgets/release_chip.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Soft card + continuous timeline rail (painted through the inter-item gap).
class ReleaseTile extends StatelessWidget {
  const ReleaseTile({
    super.key,
    required this.note,
    required this.isCurrent,
    required this.isFirst,
    required this.isLast,
    required this.expanded,
    required this.onToggle,
  });

  final ReleaseNote note;
  final bool isCurrent;
  final bool isFirst;
  final bool isLast;
  final bool expanded;
  final VoidCallback onToggle;

  static const _railWidth = 28.0;

  /// Parsing a locale's date pattern is not free — memoised per locale, since
  /// every visible tile formats its date again on every page rebuild.
  static final Map<String, DateFormat> _dateFormats = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final typeColor = note.prerelease
        ? ReleaseChip.snapshot
        : ReleaseChip.stable;
    final emphasized = isCurrent || expanded;

    return CustomPaint(
      painter: _TimelinePainter(
        lineColor: colors.outlineVariant.withValues(alpha: 0.7),
        dotColor: typeColor,
        isFirst: isFirst,
        isLast: isLast,
        emphasized: emphasized,
        railWidth: _railWidth,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: _railWidth,
          bottom: isLast ? 0 : AppSpacing.md,
        ),
        child: Material(
          color: isCurrent
              ? colors.primaryContainer.withValues(alpha: 0.4)
              : colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.medium,
            side: BorderSide(
              color: isCurrent
                  ? colors.primary.withValues(alpha: 0.4)
                  : expanded
                  ? typeColor.withValues(alpha: 0.4)
                  : colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, l10n, theme, typeColor),
              AnimatedSize(
                duration: AppMotion.medium,
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: expanded
                    ? _ExpandedBody(
                        // One language, not both: the published note carries
                        // 中文 and a folded English half, and the fold is HTML
                        // that this renderer does not implement.
                        body: note.body.isEmpty
                            ? l10n.changelogBodyEmpty
                            : localizedReleaseBody(
                                note.body,
                                Localizations.localeOf(context).toLanguageTag(),
                              ),
                        accent: typeColor,
                      )
                    : const SizedBox(width: double.infinity),
              ),
              // The GitHub release footer — divider, then a single row holding the
              // contributor badges and the button to the release's own page.
              // Always at the card's foot, expanded or not, so the strip
              // reads as part of the release the way GitHub's page does.
              Divider(
                height: 1,
                thickness: 1,
                color: colors.outlineVariant.withValues(alpha: 0.55),
              ),
              // `htmlUrl` first: it is a field read, while the contributor
              // test walks the whole multi-language body, and a GitHub release
              // always carries a URL — so this drops the guard's own scan. The
              // strip below still runs one of its own for the badges it draws.
              if (note.htmlUrl.isNotEmpty ||
                  contributorsFromBody(note.body).isNotEmpty)
                _footer(),
            ],
          ),
        ),
      ),
    );
  }

  /// The row that opens and closes the notes: kind, title, badges and date.
  Widget _header(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    Color typeColor,
  ) {
    final colors = theme.colorScheme;
    final typeIcon = note.prerelease
        ? Icons.science_outlined
        : Icons.verified_outlined;
    final title = note.name.isEmpty ? note.tagName : note.name;
    final dateLocale = intlDateLocale(Localizations.localeOf(context));
    final date = _dateFormats
        .putIfAbsent(dateLocale, () => DateFormat.yMMMd(dateLocale))
        .format(note.publishedAt.toLocal());

    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(typeIcon, size: 22, color: typeColor),
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      ReleaseChip(
                        label: note.prerelease
                            ? l10n.changelogTypePrerelease
                            : l10n.changelogTypeStable,
                        color: typeColor,
                      ),
                      if (isCurrent)
                        ReleaseChip(
                          label: l10n.changelogCurrentVersion,
                          color: colors.primary,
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
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: AppMotion.fast,
              child: Icon(Icons.expand_more, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  /// The contributor badges and the button to the release's own page.
  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          ContributorStrip(body: note.body, padding: EdgeInsets.zero),
          const Spacer(),
          if (note.htmlUrl.isNotEmpty) _GitHubButton(url: note.htmlUrl),
        ],
      ),
    );
  }
}

/// Draws the left rail through the tile **and** its bottom gap so ListView
/// clipping cannot break the line between cards.
class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.lineColor,
    required this.dotColor,
    required this.isFirst,
    required this.isLast,
    required this.emphasized,
    required this.railWidth,
  });

  final Color lineColor;
  final Color dotColor;
  final bool isFirst;
  final bool isLast;
  final bool emphasized;
  final double railWidth;

  static const _dotCenterY = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final x = railWidth / 2;
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;
    final top = isFirst ? _dotCenterY : 0.0;
    final bottom = isLast ? _dotCenterY : size.height;
    if (bottom > top) {
      canvas.drawLine(Offset(x, top), Offset(x, bottom), line);
    }

    final r = emphasized ? 6.0 : 4.0;
    if (emphasized) {
      canvas.drawCircle(
        Offset(x, _dotCenterY),
        r + 3,
        Paint()..color = dotColor.withValues(alpha: 0.28),
      );
    }
    canvas.drawCircle(Offset(x, _dotCenterY), r, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter old) =>
      old.lineColor != lineColor ||
      old.dotColor != dotColor ||
      old.isFirst != isFirst ||
      old.isLast != isLast ||
      old.emphasized != emphasized ||
      old.railWidth != railWidth;
}

/// The open release's notes, as Markdown.
class _ExpandedBody extends StatelessWidget {
  const _ExpandedBody({required this.body, required this.accent});

  final String body;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sheet = releaseNoteStyleSheet(theme, colors, accent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
          height: 1,
          thickness: 1,
          color: colors.outlineVariant.withValues(alpha: 0.55),
        ),
        ColoredBox(
          color: colors.surface.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: MarkdownBody(
              data: body,
              selectable: true,
              styleSheet: sheet,
              softLineBreak: true,
              onTapLink: (text, href, title) => openExternalLinkQuietly(
                href,
                failureLog: 'changelog link failed: $href',
              ),
              imageBuilder: platformTagIcon,
              builders: releaseNoteBuilders(colors),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact pill link to the release's own page on GitHub, styled to sit
/// alongside the contributor badges.
class _GitHubButton extends StatelessWidget {
  const _GitHubButton({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openExternalLinkQuietly(
          url,
          failureLog: 'changelog release link failed: $url',
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.open_in_new, size: 13, color: colors.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(
                AppLocalizations.of(context).changelogOpenOnGitHub,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
