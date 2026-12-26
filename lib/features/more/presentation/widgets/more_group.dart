import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:material_ui/material_ui.dart';

/// One tonal card of rows, with a hairline between them.
class MoreGroup extends StatelessWidget {
  const MoreGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 0.8,
            indent: AppSpacing.lg + 34 + AppSpacing.md,
            endIndent: AppSpacing.lg,
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.30 : 0.45,
            ),
          ),
        );
      }
      rows.add(children[i]);
    }
    // Material (not DecoratedBox) so ListTile ink paints on this ancestor —
    // a colored DecoratedBox between tile and Material asserts in debug. One
    // Material for the whole card is all it takes: every row's ink comes from
    // a ListTile or a button, so the splash is bounded by its own InkWell and
    // clipped by this card's rounded rect either way — a transparent Material
    // per row would host nothing this one does not.
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Material(
        color: moreCardSurface(colors),
        shape: moreCardShape(colors),
        clipBehavior: Clip.antiAlias,
        child: Column(children: rows),
      ),
    );
  }
}
