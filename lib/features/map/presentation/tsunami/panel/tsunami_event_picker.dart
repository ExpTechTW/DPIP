/// The tsunami sheet's event picker: the current event or a past one.
library;

import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/map/presentation/tsunami/tsunami_layer.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:dpip/shared/widgets/selectable_pill.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Matching tabs keep the historical list separate from current bulletins.
class TsunamiEventPicker extends StatelessWidget {
  const TsunamiEventPicker({super.key, required this.layer});

  final TsunamiMapLayer layer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.events,
        layer.selectedEvent,
        layer.viewingHistory,
      ]),
      builder: (context, _) {
        if (layer.events.value.isEmpty) return const SizedBox.shrink();
        final history = layer.historyEvents;
        final selected = layer.selectedEvent.value;
        return Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    SelectablePill(
                      label: l10n.tsunamiCurrent,
                      selected: !layer.viewingHistory.value,
                      onTap: () => layer.selectEvent(null),
                    ),
                    SelectablePill(
                      label: l10n.tsunamiHistory,
                      selected: layer.viewingHistory.value,
                      onTap: layer.selectHistory,
                    ),
                  ],
                ),
              ),
              if (layer.viewingHistory.value && history.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _EventMenu(
                      layer: layer,
                      history: history,
                      selected: selected,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The event the reader is browsing, as a field that opens the event list.
///
/// A menu and not pills: an event's only label is its date, and the index
/// carries past years, so there can be dozens — unlike the two or three 報 of
/// one event, which stay visible as pills next to it.
class _EventMenu extends StatelessWidget {
  const _EventMenu({
    required this.layer,
    required this.history,
    required this.selected,
  });

  final TsunamiMapLayer layer;
  final List<TsunamiBulletin> history;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = _selectedOrNewest();
    // The menu matches the field above it, so a tap opens a list under the
    // control rather than a floating card narrower than the thing that opened
    // it. Capped on a tablet, where a full-width menu would be a wall.
    final rowWidth =
        math.min(MediaQuery.sizeOf(context).width - 2 * AppSpacing.lg, 360.0) -
        2 * AppSpacing.sm;
    final expandable = history.length > 1;
    final chip = _chip(context, event, theme: theme, expandable: expandable);
    // One past event is nothing to choose between: the chip states it instead
    // of opening a menu with a single row.
    if (!expandable) return chip;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      animated: true,
      style: MapChipButton.menuStyle(context),
      builder: (context, controller, _) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.small,
          onTap: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: chip,
        ),
      ),
      menuChildren: [
        MapMenuScrollView(
          children: [
            for (final item in history)
              _menuRow(
                context,
                item,
                theme: theme,
                selected: item.number == event.number,
                width: rowWidth,
              ),
          ],
        ),
      ],
    );
  }

  /// The field: the picked [event]'s date, with an arrow when there is a list to
  /// open.
  Widget _chip(
    BuildContext context,
    TsunamiBulletin event, {
    required ThemeData theme,
    required bool expandable,
  }) {
    final colors = theme.colorScheme;
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppRadius.small,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                AppLocalizations.of(context).tsunamiEvent,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // The date is the field's value: it takes the rest of the row and
              // ellipsises rather than overflow on a long month name.
              Expanded(
                child: Text(
                  tsunamiEventLabel(context, event),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (expandable) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.expand_more,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// One event in the opened list.
  Widget _menuRow(
    BuildContext context,
    TsunamiBulletin item, {
    required ThemeData theme,
    required bool selected,
    required double width,
  }) {
    final colors = theme.colorScheme;
    return MenuItemButton(
      onPressed: () => layer.selectEvent(item.number),
      style: MapChipButton.rowStyle(
        selected
            ? colors.primaryContainer.withValues(alpha: 0.45)
            : Colors.transparent,
      ),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tsunamiEventLabel(context, item),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${item.report} · ${item.type}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check, size: 18, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }

  /// The picked event, or the newest one the list holds when none is picked.
  TsunamiBulletin _selectedOrNewest() {
    for (final event in history) {
      if (event.number == selected) return event;
    }
    return history.first;
  }
}

/// One event's label: its send time in Taipei, the only thing that tells two
/// events apart for a reader (`no` is CWA's internal event code).
///
/// The pattern is the locale's own (`yMd` + `Hm`), so a reader in en-US gets
/// `4/3/2024 11:10` and a reader in zh-TW `2024/4/3 11:10` — the same date
/// order every other date on that reader's device has.
String tsunamiEventLabel(BuildContext context, TsunamiBulletin event) {
  final locale = Localizations.localeOf(context);
  final format = DateFormat.yMMMd(intlDateLocale(locale)).add_Hm();
  return format.format(
    AppTime.taipei(
      DateTime.fromMillisecondsSinceEpoch(event.sent, isUtc: true),
    ),
  );
}
