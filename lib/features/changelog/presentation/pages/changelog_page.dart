/// Changelog list — GitHub releases, newest first, accordion detail.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/changelog/domain/update_check.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_contributors.dart';
import 'package:dpip/features/changelog/presentation/widgets/release_note_markdown.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:dpip/shared/widgets/async/async_view.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-screen release list (More → 更新日誌). One row expands at a time;
/// ETag revalidation keeps pull-to-refresh cheap when nothing changed.
class ChangelogPage extends StatefulWidget {
  const ChangelogPage({super.key});

  @override
  State<ChangelogPage> createState() => _ChangelogPageState();
}

class _ChangelogPageState extends State<ChangelogPage> {
  String? _installedVersion;

  /// Tag of the single open row; `null` = all collapsed.
  String? _expandedTag;
  bool _didAutoExpand = false;
  final _refresh = RefreshSignal();

  /// Everything fetched so far, oldest page last.
  ///
  /// Pages accumulate here rather than being re-fetched whole: a snapshot is
  /// published on every push, so the list only grows, and re-reading all of it
  /// to add thirty entries would get slower every week.
  final List<ReleaseNote> _notes = [];
  final ScrollController _scroll = ScrollController();
  int _page = 1;
  bool _loading = false;

  /// A page shorter than the API's own page size is the last one — GitHub says
  /// so by answering short, and that is cheaper than parsing the `Link` header
  /// the response also carries.
  bool _exhausted = false;

  /// Whether snapshots are shown alongside releases.
  ///
  /// **On by default**: the page's job is to say what has changed, and a
  /// snapshot is a change that shipped. Hiding them would mean a build someone
  /// is actually running has no entry — every commit on main publishes one, so
  /// most installed builds *are* snapshots, and the row marked "installed"
  /// would be missing for them.
  ///
  /// The toggle is for the opposite want: someone tracking releases only, who
  /// can turn the rest off.
  bool _showSnapshots = true;

  List<ReleaseNote> get _visible => _showSnapshots
      ? _notes
      : [
          for (final note in _notes)
            if (!note.prerelease) note,
        ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // The build's own name, not the platform's: `PackageInfo.version` is the
    // train Apple was told (`26.1.0`), which every snapshot in a release cycle
    // shares. Marking "installed" against it would tick the wrong entry.
    AppBuild.ensureLoaded().then((_) {
      if (mounted) setState(() => _installedVersion = AppBuild.label);
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _refresh.dispose();
    super.dispose();
  }

  /// Fetches the next page while the reader is still a screen away from the
  /// end, so the list grows before it runs out under them.
  void _onScroll() {
    if (!_scroll.hasClients || _loading || _exhausted) return;
    final remaining = _scroll.position.maxScrollExtent - _scroll.offset;
    if (remaining < MediaQuery.sizeOf(context).height) _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _exhausted) return;
    setState(() => _loading = true);
    final result = await context.read<ChangelogRepository>().releases(
      page: _page + 1,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case Ok(:final value):
          _page++;
          if (value.length < ChangelogRepository.pageSize) _exhausted = true;
          // Guard against a duplicate: page one merges `/releases/latest`,
          // which can also appear on a later page.
          final seen = {for (final n in _notes) n.tagName};
          _notes.addAll(value.where((n) => !seen.contains(n.tagName)));
        case Err():
          // A failed page is not an error state — the list already on screen
          // is still good. Scrolling again retries.
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final repo = context.read<ChangelogRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.changelogTitle),
        actions: [
          // Everything shows by default; this narrows it to releases. An
          // action rather than a setting, because it changes what this one
          // page shows and nothing else.
          IconButton(
            onPressed: () => setState(() => _showSnapshots = !_showSnapshots),
            isSelected: _showSnapshots,
            icon: const Icon(Icons.science_outlined),
            selectedIcon: const Icon(Icons.science),
            tooltip: l10n.changelogShowSnapshots,
          ),
        ],
      ),
      body: AsyncView<List<ReleaseNote>>(
        future: () => repo.releases(page: 1),
        refreshSignal: _refresh,
        isEmpty: (notes) => notes.isEmpty,
        empty: (_) => EmptyView(
          icon: Icons.history_outlined,
          message: l10n.changelogEmpty,
        ),
        builder: (context, notes) {
          _seedFirstPage(notes);
          final visible = _visible;
          _maybeAutoExpand(visible);
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _notes.clear();
                _page = 1;
                _exhausted = false;
              });
              _refresh.fire();
            },
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              // One extra row while more is coming, for the spinner.
              itemCount: visible.length + (_exhausted ? 0 : 1),
              itemBuilder: (context, index) {
                if (index >= visible.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }
                final note = visible[index];
                return _ReleaseTile(
                  note: note,
                  isCurrent: _isCurrent(note),
                  isFirst: index == 0,
                  isLast: index == visible.length - 1 && _exhausted,
                  expanded: _expandedTag == note.tagName,
                  onToggle: () => setState(() {
                    _expandedTag = _expandedTag == note.tagName
                        ? null
                        : note.tagName;
                  }),
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// Adopts the first page `AsyncView` fetched, so it is not fetched twice.
  ///
  /// The page owns the accumulated list from then on; `AsyncView` keeps owning
  /// the loading and error states for that first request, which is the one
  /// where there is nothing on screen yet to fall back to.
  void _seedFirstPage(List<ReleaseNote> notes) {
    if (_notes.isNotEmpty || notes.isEmpty) return;
    _notes.addAll(notes);
    if (notes.length < ChangelogRepository.pageSize) _exhausted = true;
  }

  void _maybeAutoExpand(List<ReleaseNote> notes) {
    if (_didAutoExpand || notes.isEmpty) return;
    _didAutoExpand = true;
    final current = notes.where(_isCurrent).firstOrNull;
    final tag = current?.tagName ?? notes.first.tagName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _expandedTag == null) {
        setState(() => _expandedTag = tag);
      }
    });
  }

  /// Compiled once. `_isCurrent` runs per visible tile per rebuild, and Dart
  /// interns nothing — every `RegExp(...)` compiles a fresh pattern.
  static final RegExp _vPrefix = RegExp(r'^v');

  bool _isCurrent(ReleaseNote note) {
    final installed = _installedVersion;
    if (installed == null) return false;
    final tag = note.tagName.replaceFirst(_vPrefix, '');
    final name = note.name.replaceFirst(_vPrefix, '');
    return tag == installed || name == installed;
  }
}

/// Soft card + continuous timeline rail (painted through the inter-item gap).
class _ReleaseTile extends StatelessWidget {
  const _ReleaseTile({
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

  static const _stable = Color(0xFF2E7D32);
  static const _prerelease = Color(0xFFEF6C00);
  static const _railWidth = 28.0;

  /// Parsing a locale's date pattern is not free — memoised per locale, since
  /// every visible tile formats its date again on every page rebuild.
  static final Map<String, DateFormat> _dateFormats = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final typeColor = note.prerelease ? _prerelease : _stable;
    final typeIcon = note.prerelease
        ? Icons.science_outlined
        : Icons.verified_outlined;
    final title = note.name.isEmpty ? note.tagName : note.name;
    final dateLocale = intlDateLocale(Localizations.localeOf(context));
    final date = _dateFormats
        .putIfAbsent(dateLocale, () => DateFormat.yMMMd(dateLocale))
        .format(note.publishedAt.toLocal());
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
              InkWell(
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
                                _TypeChip(
                                  label: note.prerelease
                                      ? l10n.changelogTypePrerelease
                                      : l10n.changelogTypeStable,
                                  color: typeColor,
                                ),
                                if (isCurrent)
                                  _TypeChip(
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
                        child: Icon(
                          Icons.expand_more,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      ContributorStrip(
                        body: note.body,
                        padding: EdgeInsets.zero,
                      ),
                      const Spacer(),
                      if (note.htmlUrl.isNotEmpty)
                        _GitHubButton(url: note.htmlUrl),
                    ],
                  ),
                ),
            ],
          ),
        ),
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
              onTapLink: (text, href, title) => _openLink(href),
              imageBuilder: platformTagIcon,
              builders: releaseNoteBuilders(colors),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openLink(String? href) async {
    if (href == null || href.isEmpty) return;
    final uri = Uri.tryParse(href);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e, st) {
      Log.handle(e, st, 'changelog link failed: $href');
    }
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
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
        onTap: () => _open(context),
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

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e, st) {
      Log.handle(e, st, 'changelog release link failed: $url');
    }
  }
}
