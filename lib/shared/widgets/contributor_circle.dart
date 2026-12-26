/// The circles of a stack of contributors: a face, and the `+N` after the last
/// one that fits.
library;

import 'package:material_ui/material_ui.dart';

/// One contributor's picture in a ringed circle; until [image] is there, the
/// initial of the [login].
class ContributorCircle extends StatelessWidget {
  const ContributorCircle({
    super.key,
    required this.login,
    required this.image,
    required this.size,
    required this.ringColor,
    required this.fontSize,
  });

  final String login;
  final ImageProvider? image;

  /// The diameter, the ring included.
  final double size;

  /// The colour of the card behind, so that overlaps read as layers.
  final Color ringColor;

  /// The size of the initial.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceContainerHighest,
        border: Border.all(color: ringColor, width: 2),
      ),
      child: CircleAvatar(
        radius: size / 2 - 2,
        backgroundColor: colors.surfaceContainerHighest,
        foregroundImage: image,
        child: image == null
            ? Text(
                login.isEmpty ? '?' : login[0].toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: fontSize,
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              )
            : null,
      ),
    );
  }
}

/// The `+N` tail of a stack, for the contributors it could not hold.
class ContributorCountCircle extends StatelessWidget {
  const ContributorCountCircle({
    super.key,
    required this.count,
    required this.size,
    required this.ringColor,
    required this.fontSize,
  });

  final int count;

  /// The diameter, the ring included.
  final double size;

  /// The colour of the card behind, as on [ContributorCircle].
  final Color ringColor;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceContainerHighest,
        border: Border.all(color: ringColor, width: 2),
      ),
      child: Text(
        '+$count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: fontSize,
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
