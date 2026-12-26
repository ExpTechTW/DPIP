import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/build_release.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/more/presentation/widgets/hero/version_contributors.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/release_chip.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// This install's identity — the logo, the label, and which train it belongs
/// to — sized to lead the block.
///
/// A DPIP label is either a plain `X.Y` (a release, `26.1`) or a weekly
/// snapshot name (`26w33b`), and the two answer different questions: a release
/// is what the stores ship, a snapshot is what a tester runs between them.
/// Naming the current one here means a bug report can quote itself without
/// digging through settings, and a tester looking at a lagging device can see
/// at a glance which of the two trains it is sitting on.
///
/// The distinction is made by shape, not by lookup: the version string *is*
/// the channel under the current scheme (a release label is `\d+\.\d+`, a
/// snapshot is anything else).
///
/// The layout borrows the phone's "About" page voice — the mark small at the
/// top, and the version number as the thing the eye lands on — so the number,
/// not the card, is what reads first. The card itself is flat, one tonal
/// surface like the three cards across from it, and carries no gradient of its
/// own: the only colour beyond text and badge is the [ShaderMask] gradient the
/// number is painted in.
class VersionCard extends StatefulWidget {
  const VersionCard({super.key});

  @override
  State<VersionCard> createState() => _VersionCardState();
}

class _VersionCardState extends State<VersionCard> {
  /// The contributors of the release this build answers for. A build that no
  /// published release names yet (a local/dev build, or a snapshot newer than
  /// the fetched page) falls back to the newest note's contributors — the
  /// closest published record — so the card is never bare once any note has
  /// been fetched. Empty only when the fetch itself fails.
  List<ReleaseContributor> _contributors = const [];

  /// Whether the avatar slot shows a skeleton. True from the first frame and
  /// **stays true when the fetch fails**: a failed request is indistinguishable
  /// from a slow one to the reader, and collapsing the slot would move the
  /// badge row and make the card feel broken — so the placeholder persists
  /// until real data replaces it.
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContributors();
  }

  Future<void> _loadContributors() async {
    final result = await context.read<ChangelogRepository>().releases(page: 1);
    if (!mounted) return;
    setState(() {
      // Failure keeps the skeleton: `_loading` stays true, and the strip
      // below renders the placeholder instead of collapsing.
      switch (result) {
        case Ok(:final value):
          _loading = false;
          final note = releaseForBuild(value, AppBuild.label);
          _contributors = note == null
              ? const []
              : contributorsFromBody(note.body);
        case Err():
          Log.debug(
            'version card contributors: fetch failed: '
            '${result.failureOrNull}',
          );
      }
    });
  }

  /// The number's gradient, derived from the version string itself so every
  /// build wears its own colours — 26w34a is one pair, 26w34b another — and
  /// any one build stays stable across reloads. Two hues off the golden
  /// angle (137.5°) harmonise regardless of the hash's starting point; the
  /// lightness flips with the theme so the glyphs read on the card surface.
  static List<Color> _hashGradient(String seed, Brightness brightness) {
    var h = 7;
    for (final rune in seed.runes) {
      h = (h * 31 + rune) & 0x7fffffff;
    }
    final base = h % 360;
    const saturation = 0.62;
    final light = brightness == Brightness.dark ? 0.70 : 0.46;
    return [
      HSLColor.fromAHSL(1, base.toDouble(), saturation, light).toColor(),
      HSLColor.fromAHSL(
        1,
        (base + 137.508) % 360,
        saturation,
        light - 0.10,
      ).toColor(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = AppBuild.label;
    final stable = isReleaseLabel(label);
    final typeColor = stable ? ReleaseChip.stable : ReleaseChip.snapshot;
    final train = AppBuild.train;
    return Material(
      color: moreCardSurface(colors),
      shape: moreCardShape(colors),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: AppRadius.large,
        onTap: () => context.pushNamed(AppRoutes.versionNotes),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.small,
                    child: Image.asset(
                      'assets/DPIP.png',
                      width: 36,
                      height: 36,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DPIP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          l10n.moreTagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ],
              ),
              const Spacer(),
              // Gradient number, not a plain rect fill: the one stroke of
              // colour the flat card permits. White under srcIn — the gradient
              // takes over the glyphs entirely. FittedBox keeps it on one line
              // on narrow phones so the fixed-height card never overflows.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: ShaderMask(
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _hashGradient(train, theme.brightness),
                  ).createShader(rect),
                  child: Text(
                    train,
                    maxLines: 1,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1,
                    ),
                  ),
                ),
              ),
              // Fine print below the number: a snapshot is named for the week
              // it was cut, so it prints its own label; a release's label is
              // identical to the train above, so it prints the platform's
              // recorded version instead (what Settings → app shows).
              const SizedBox(height: 2),
              Text(
                stable ? (AppBuild.platformVersion ?? train) : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_loading || _contributors.isNotEmpty) ...[
                // The strip sits between the fine-print version and the
                // type badge — a band of faces under the number. While the
                // fetch is in flight the slot is reserved by a skeleton, so
                // the badge row below never jumps when the avatars land.
                _loading
                    ? const VersionContributorsSkeleton()
                    : VersionContributors(contributors: _contributors),
                const SizedBox(height: AppSpacing.sm),
              ],
              // Same treatment as the changelog's type chip: tinted wash,
              // hairline of the same hue, coloured label — not a solid fill,
              // which is the one marker the changelog never uses. The badge
              // is followed by the day the build was cut.
              Row(
                children: [
                  Flexible(
                    child: ReleaseChip(
                      label: stable
                          ? l10n.moreVersionStable
                          : l10n.moreVersionSnapshot,
                      color: typeColor,
                      maxLines: 1,
                    ),
                  ),
                  if (AppBuild.buildDate.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.sm),
                    // A snapshot's date can outgrow the narrow card, so the
                    // stamp yields rather than overflow the row.
                    Flexible(
                      child: Text(
                        AppBuild.buildDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
