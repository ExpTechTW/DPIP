import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/more/domain/developer_note.dart';
import 'package:dpip/features/more/presentation/widgets/more_card_style.dart';
import 'package:material_ui/material_ui.dart';

/// The developers' current word, right under the support callout.
///
/// A quiet flat card, one step below the hero column: it asks nothing and it
/// is not an entry point, so it carries the same neutral surface as the
/// announcement card but none of its link affordance. The copy lives in
/// [developerNoteFor] — Dart, not ARB, because a note about a live incident
/// is outdated by the time an ARB change reaches a store build.
class DeveloperNoteCard extends StatelessWidget {
  const DeveloperNoteCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final note = developerNoteFor(Localizations.localeOf(context).toString());
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Material(
        color: moreCardSurface(colors),
        shape: moreCardShape(colors),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.surfaceContainerHighest,
                    ),
                    child: Icon(
                      Icons.chat_bubble_outline,
                      color: colors.onSurfaceVariant,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          note.date,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                note.body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
