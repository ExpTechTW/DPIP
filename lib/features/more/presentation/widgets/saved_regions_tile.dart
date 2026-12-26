import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/settings/region_store.dart';
import 'package:dpip/features/more/presentation/widgets/more_icon_chip.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The saved-regions row: expands in place into the list, where each region can
/// be replaced or removed and a new one added.
class SavedRegionsTile extends StatefulWidget {
  const SavedRegionsTile({super.key});

  @override
  State<SavedRegionsTile> createState() => _SavedRegionsTileState();
}

class _SavedRegionsTileState extends State<SavedRegionsTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final saved = context.select<RegionStore, List<String>>(
      (store) => store.savedCodes,
    );
    final canAdd = saved.length < RegionStore.maxSaved;

    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 2,
          ),
          horizontalTitleGap: AppSpacing.md,
          leading: const MoreIconChip(icon: Icons.pin_drop_outlined),
          title: Text(
            l10n.regionManageTitle,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(fontWeight: FontWeight.w500),
          ),
          trailing: Icon(
            _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            size: 20,
            color: colors.onSurfaceVariant.withValues(alpha: 0.65),
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              children: [
                if (saved.isEmpty)
                  _SavedRegionEmpty(message: l10n.regionEmpty)
                else
                  for (final code in saved)
                    _SavedRegionRow(
                      code: code,
                      onTap: () => _showRegionActions(context, code),
                    ),
                if (canAdd) ...[
                  if (saved.isNotEmpty) const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.pushNamed(
                        AppRoutes.regionSelect,
                        queryParameters: const {'returnToMore': '1'},
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.regionAddButton),
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.regionSelectCount(
                          saved.length,
                          RegionStore.maxSaved,
                        ),
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          crossFadeState: _expanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
          sizeCurve: Curves.easeOut,
        ),
      ],
    );
  }

  Future<void> _showRegionActions(BuildContext context, String code) async {
    final directory = context.read<TownDirectory>();
    final town = directory.byCode(code);
    final title = town == null ? code : '${town.cityName} ${town.townName}';
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title)),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(AppLocalizations.of(context).regionEdit),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.pushNamed(
                  AppRoutes.regionSelect,
                  queryParameters: {'replace': code, 'returnToMore': '1'},
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(
                MaterialLocalizations.of(context).deleteButtonTooltip,
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.read<RegionStore>().removeSaved(code);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: Text(MaterialLocalizations.of(context).cancelButtonLabel),
              onTap: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }
}

class _SavedRegionRow extends StatelessWidget {
  const _SavedRegionRow({required this.code, required this.onTap});

  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final directory = context.read<TownDirectory>();
    final town = directory.byCode(code);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      leading: const Icon(Icons.location_on_outlined),
      title: Text(town?.townName ?? code),
      subtitle: Text(town?.cityName ?? ''),
      trailing: const Icon(Icons.more_horiz),
      onTap: onTap,
    );
  }
}

/// The relationship note: alerts follow GPS, saved regions only change the
/// home screen. Rendered as a bold slogan row inside the Region group, right
/// under the saved-regions row — reads at a glance, no second card.
class SavedRegionsNote extends StatelessWidget {
  const SavedRegionsNote({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm + 2,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Icons.location_on_outlined,
                size: 18,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.regionSaveNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedRegionEmpty extends StatelessWidget {
  const _SavedRegionEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
