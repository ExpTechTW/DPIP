/// The one line of a small card in the More page's hero block.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Badge, label, trailing arrow — the same construction on every small card,
/// so the right column reads as one aligned stack.
class HeroCardRow extends StatelessWidget {
  const HeroCardRow({
    super.key,
    required this.badge,
    required this.label,
    required this.ink,
    required this.arrowColor,
    this.arrow = Icons.open_in_new,
  });

  /// A [HeroCardBadge], or one with a mark of its own around it.
  final Widget badge;

  final String label;

  /// The label's colour.
  final Color ink;

  final Color arrowColor;

  /// Where the tap leads: out of the app, or to a page of it.
  final IconData arrow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          badge,
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600, color: ink),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(arrow, size: 14, color: arrowColor),
        ],
      ),
    );
  }
}

/// The filled circle with an icon that leads a [HeroCardRow].
class HeroCardBadge extends StatelessWidget {
  const HeroCardBadge({
    super.key,
    required this.icon,
    required this.fill,
    required this.ink,
  });

  final IconData icon;
  final Color fill;

  /// The icon's colour.
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
      child: Icon(icon, color: ink, size: 19),
    );
  }
}
