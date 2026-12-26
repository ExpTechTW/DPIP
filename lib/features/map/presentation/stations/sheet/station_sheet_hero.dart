/// The station sheet's header: which station is open and what it reads now.
library;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Station name / reading that scale up when the sheet snaps flush — fills the
/// hero band so a full-height sheet doesn't look like a short card on a void.
class StationSheetHero extends StatefulWidget {
  const StationSheetHero({
    super.key,
    required this.extent,
    required this.name,
    required this.onClose,
    this.subtitle,
    this.reading,
    this.readingIcon,
    this.valueColor,
  });

  final ValueListenable<double> extent;
  final String name;
  final String? subtitle;
  final String? reading;
  final Widget? readingIcon;
  final Color? valueColor;
  final VoidCallback onClose;

  @override
  State<StationSheetHero> createState() => _StationSheetHeroState();
}

class _StationSheetHeroState extends State<StationSheetHero>
    with SheetExtentFlag {
  @override
  ValueListenable<double> get sheetExtent => widget.extent;

  @override
  bool sheetFlagFrom(double extent) => sheetExtentIsAtTop(extent);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expanded = sheetFlag;
    final nameStyle = expanded
        ? theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    final subStyle =
        (expanded ? theme.textTheme.bodyMedium : theme.textTheme.bodySmall)
            ?.copyWith(color: colors.onSurfaceVariant);
    final readingStyle = expanded
        ? theme.textTheme.displayMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
            height: 1,
          )
        : theme.textTheme.displaySmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
            height: 1,
          );
    final dotSize = expanded ? 14.0 : 10.0;

    // No AnimatedSize here — it + DSS resize trips semantics.parentDataDirty.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        expanded ? AppSpacing.md : 0,
        AppSpacing.sm,
        expanded ? AppSpacing.md : AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.valueColor case final dot?) ...[
                Padding(
                  padding: EdgeInsets.only(
                    top: expanded ? 8 : 5,
                    right: AppSpacing.sm,
                  ),
                  child: AnimatedContainer(
                    duration: AppMotion.medium,
                    curve: Curves.easeOutCubic,
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 2),
                    ),
                  ),
                ),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: AppMotion.medium,
                      curve: Curves.easeOutCubic,
                      style: nameStyle ?? const TextStyle(),
                      child: Text(widget.name),
                    ),
                    if (widget.subtitle case final sub?)
                      AnimatedDefaultTextStyle(
                        duration: AppMotion.medium,
                        curve: Curves.easeOutCubic,
                        style: subStyle ?? const TextStyle(),
                        child: Text(sub),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: l10n.commonClose,
                visualDensity: VisualDensity.compact,
                onPressed: widget.onClose,
              ),
            ],
          ),
          if (widget.reading case final reading?) ...[
            SizedBox(height: expanded ? AppSpacing.md : AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.readingIcon case final icon?) ...[
                  icon,
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: AppMotion.medium,
                    curve: Curves.easeOutCubic,
                    style: readingStyle ?? const TextStyle(),
                    child: Text(reading),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
