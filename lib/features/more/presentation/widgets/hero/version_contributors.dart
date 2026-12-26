import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/release_note.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:dpip/shared/widgets/contributor_circle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// The skeleton that reserves the contributor slot while the changelog fetch
/// is in flight — three dim circles at the stack's natural footprint, so the
/// card keeps its height from the first frame and the swap to real avatars
/// moves nothing below it.
class VersionContributorsSkeleton extends StatelessWidget {
  const VersionContributorsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fill = colors.surfaceContainerHighest.withValues(alpha: 0.45);
    return SizedBox(
      width: 3 * VersionContributors._extra + VersionContributors._size,
      height: VersionContributors._size,
      child: Stack(
        children: [
          for (var i = 0; i < 3; i++)
            Positioned(
              left: i * VersionContributors._extra,
              child: Container(
                width: VersionContributors._size - 4,
                height: VersionContributors._size - 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: Border.all(color: moreCardSurface(colors), width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A width-adaptive stack of contributor avatars for the version card.
///
/// Allocates as many avatars as the card's width offers — as the card is
/// narrow, the stack fits ~5 or 6 before the rest fold into a `+N` chip. Every
/// avatar loads its bytes through [ChangelogRepository.avatarBytes], so the
/// picture round-trips the app's ETag store just like the changelog's strip.
class VersionContributors extends StatelessWidget {
  const VersionContributors({super.key, required this.contributors});

  final List<ReleaseContributor> contributors;

  /// How much of each avatar the next one covers.
  static const double _overlap = 14;

  /// Avatar circle diameter, including the border.
  static const double _size = 30;

  /// Horizontal advance per avatar — size minus the overlap, so the far edge
  /// of each circle sits exactly under the previous one's border.
  static const double _extra = _size - _overlap;

  @override
  Widget build(BuildContext context) {
    if (contributors.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        // +N chip keeps its own width, counted after every full avatar.
        final chipWidth = _size - 4 + AppSpacing.xs;
        var shown = 1;
        // First avatar takes _size; each further one adds (size - overlap).
        var used = _size;
        while (shown < contributors.length &&
            used + _extra + chipWidth <= constraints.maxWidth) {
          used += _extra;
          shown++;
        }
        final hidden = contributors.length - shown;
        return SizedBox(
          width: used + (hidden > 0 ? chipWidth : 0),
          height: _size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < shown; i++)
                Positioned(
                  left: i * _extra,
                  child: _VersionAvatar(contributor: contributors[i]),
                ),
              if (hidden > 0)
                Positioned(
                  left: used + AppSpacing.xs,
                  child: ContributorCountCircle(
                    count: hidden,
                    size: _size - 4,
                    ringColor: moreCardSurface(Theme.of(context).colorScheme),
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One avatar circle on the version card — loads its bytes via the shared
/// changelog repository, then paints them; until then, the login's initial.
class _VersionAvatar extends StatefulWidget {
  const _VersionAvatar({required this.contributor});

  final ReleaseContributor contributor;

  @override
  State<_VersionAvatar> createState() => _VersionAvatarState();
}

class _VersionAvatarState extends State<_VersionAvatar> {
  MemoryImage? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bytes = await context.read<ChangelogRepository>().avatarBytes(
      widget.contributor.login,
    );
    if (!mounted) return;
    setState(() {
      _image = switch (bytes) {
        Ok(:final value) => MemoryImage(value),
        Err() => null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.contributor.login,
      child: GestureDetector(
        onTap: () async {
          final uri = Uri.tryParse(widget.contributor.htmlUrl);
          if (uri == null) return;
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
        child: ContributorCircle(
          login: widget.contributor.login,
          image: _image,
          size: VersionContributors._size,
          ringColor: moreCardSurface(Theme.of(context).colorScheme),
          fontSize: 11,
        ),
      ),
    );
  }
}
