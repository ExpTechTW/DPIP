/// The small tinted label beside a release's name.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// A label such as the kind of a release: a tinted wash with a hairline of the
/// same hue and coloured text, not a solid fill.
class ReleaseChip extends StatelessWidget {
  const ReleaseChip({
    super.key,
    required this.label,
    required this.color,
    this.maxLines,
  });

  /// Stable = green, snapshot = orange — one pairing for the changelog, the
  /// version notes and the version card, so a badge and the entry it leads to
  /// agree without any logic in between.
  static const Color stable = Color(0xFF2E7D32);
  static const Color snapshot = Color(0xFFEF6C00);

  final String label;
  final Color color;

  /// Cuts the label off with an ellipsis after this many lines; null lets it
  /// wrap.
  final int? maxLines;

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
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
