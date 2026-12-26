import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_filter/report_filter_card.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const List<String> _sortKeys = ['time', 'intensity', 'magnitude', 'depth'];

String _sortLabel(AppLocalizations l10n, String key) => switch (key) {
  'time' => l10n.reportFilterSortTime,
  'intensity' => l10n.reportFilterSortIntensity,
  'magnitude' => l10n.reportFilterSortMagnitude,
  'depth' => l10n.reportFilterSortDepth,
  _ => key,
};

/// What the list is sorted by, and in which direction.
Widget reportFilterSortCard(
  AppLocalizations l10n, {
  required String sort,
  required String order,
  required ValueChanged<String> onSort,
  required ValueChanged<String> onOrder,
}) {
  return ReportFilterCard(
    icon: Icons.sort,
    title: l10n.reportFilterSort,
    trailing: ReportFilterValuePill(
      label:
          '${_sortLabel(l10n, sort)} · '
          '${order == 'desc' ? l10n.reportFilterOrderDesc : l10n.reportFilterOrderAsc}',
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final key in _sortKeys)
              ChoiceChip(
                label: Text(_sortLabel(l10n, key)),
                selected: sort == key,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  onSort(key);
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
              value: 'desc',
              icon: const Icon(Icons.arrow_downward, size: 18),
              label: Text(l10n.reportFilterOrderDesc),
            ),
            ButtonSegment(
              value: 'asc',
              icon: const Icon(Icons.arrow_upward, size: 18),
              label: Text(l10n.reportFilterOrderAsc),
            ),
          ],
          selected: {order},
          onSelectionChanged: (next) {
            HapticFeedback.selectionClick();
            onOrder(next.first);
          },
        ),
      ],
    ),
  );
}

/// The date range, with a button to clear it once one is set.
Widget reportFilterDateCard(
  AppLocalizations l10n,
  ThemeData theme, {
  required DateFormat format,
  required DateTimeRange? dates,
  required VoidCallback onPick,
  required VoidCallback onClear,
}) {
  return ReportFilterCard(
    icon: Icons.date_range_outlined,
    title: l10n.reportFilterDate,
    trailing: ReportFilterValuePill(
      label: dates == null
          ? l10n.reportFilterAny
          : l10n.reportFilterRange(
              format.format(dates.start),
              format.format(dates.end),
            ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(
                  dates == null
                      ? l10n.reportFilterDatePick
                      : l10n.reportFilterRange(
                          format.format(dates.start),
                          format.format(dates.end),
                        ),
                ),
              ),
            ),
            if (dates != null) ...[
              const SizedBox(width: AppSpacing.sm),
              IconButton.filledTonal(
                tooltip: l10n.reportFilterReset,
                onPressed: onClear,
                icon: const Icon(Icons.clear),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.reportFilterDateStartNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.reportFilterDateEndNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}
