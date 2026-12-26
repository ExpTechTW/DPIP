/// The typhoon sheet's bulletin: the focused storm's name, the picker between
/// active storms, and the fact table.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_bulletin_data.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_fact_table.dart';
import 'package:dpip/features/map/presentation/typhoon/panel/typhoon_storm_badges.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/features/typhoon/domain/cyclone_identity.dart';
import 'package:dpip/features/typhoon/domain/typhoon_intensity.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/selectable_pill.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Header + CWA-worded fact sheet (position / motion / intensity / radii).
class TyphoonBulletin extends StatefulWidget {
  const TyphoonBulletin({
    super.key,
    required this.layer,
    required this.extent,
    required this.peekExtent,
  });

  final TyphoonMapLayer layer;
  final ValueListenable<double> extent;

  /// The sheet's collapsed height, as a fraction of the screen: what the map
  /// has to leave free below when it frames the storm.
  final double peekExtent;

  @override
  State<TyphoonBulletin> createState() => _TyphoonBulletinState();
}

/// Self-listens to [TyphoonBulletin.extent] for just the `atTop` flip — the same
/// technique as [SheetGrip] — instead of merging `extent` straight into the
/// [ListenableBuilder] below. `extent` used to sit in that same
/// `Listenable.merge`, which fired this whole bulletin's rebuild (cyclone-name
/// formatting, the picker menu, the position/wind/pressure table) on every
/// pixel of the sheet's drag, even though only four style choices below
/// actually read `atTop`. `setState` only runs when the derived boolean
/// changes, so the bulletin now rebuilds on data updates plus the (rare) top
/// threshold crossing — not on every drag tick.
class _TyphoonBulletinState extends State<TyphoonBulletin>
    with SheetExtentFlag<TyphoonBulletin> {
  @override
  ValueListenable<double> get sheetExtent => widget.extent;

  @override
  bool sheetFlagFrom(double extent) => sheetExtentIsAtTop(extent);

  @override
  Widget build(BuildContext context) {
    final layer = widget.layer;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final useZh = Localizations.localeOf(context).languageCode == 'zh';
    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = size.height * widget.peekExtent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      layer.rememberFrameMetrics(
        viewport: size,
        topInset: topInset,
        bottomInset: bottomInset,
      );
    });

    return ListenableBuilder(
      listenable: Listenable.merge([
        layer.summary,
        layer.track,
        layer.selectedCycloneKey,
      ]),
      builder: (context, _) {
        // Sheet SoT = selected track. Index summary is only a fallback when
        // `/track` has no entry for the focused key — never mix fields across
        // two storms (summary name + track metrics used to cross-wire).
        final track = layer.selectedTrack;
        final summary = track == null ? layer.summary.value : null;
        final atTop = sheetFlag;

        if (track == null && summary == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Text(
              l10n.typhoonNoActive,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          );
        }

        final data = TyphoonBulletinData.from(track: track, summary: summary);
        final dataTime = _bulletinTime(layer.bulletinSecond);
        final options = _cycloneOptions(l10n);
        final multi = options.length > 1;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            atTop ? AppSpacing.md : 0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hero(data, theme: theme, l10n: l10n),
              if (dataTime != null || multi) ...[
                const SizedBox(height: AppSpacing.sm),
                _pickerRow(
                  options: options,
                  dataTime: dataTime,
                  theme: theme,
                  l10n: l10n,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              buildTyphoonFactTable(
                data: data,
                useZh: useZh,
                theme: theme,
                l10n: l10n,
              ),
            ],
          ),
        );
      },
    );
  }

  /// The storm's name with its serial and intensity marks.
  Widget _hero(
    TyphoonBulletinData data, {
    required ThemeData theme,
    required AppLocalizations l10n,
  }) {
    final colors = theme.colorScheme;
    final TyphoonBulletinData(:name, :cwaName, :tyNo, :tdNo) = data;
    final spec = cycloneTitleSpec(
      name: name,
      cwaName: cwaName,
      tyNo: tyNo,
      tdNo: tdNo,
    );
    // The CWA name is the hero; the TY/TD serial is secondary and sits in
    // its own badge, never appended to the name. A TD has no name of its
    // own, so the hero falls back to the bare "tropical depression" class —
    // the serial (TD 19) already lives in the badge.
    final title =
        spec.displayName ??
        (spec.isTyphoon
            ? cycloneSheetTitle(l10n, name: name)
            : l10n.typhoonIntensityTd);
    final serialBadge = switch ((spec.isTyphoon, spec.number)) {
      (true, final n?) => l10n.typhoonTyNo(n),
      (false, final n?) => l10n.typhoonTdNo(n),
      _ => null,
    };
    final engName = presentText(name);
    // The English line shows when it adds information the hero lacks (it
    // has no name of its own, or carries a different one).
    final showEng =
        engName != null &&
        engName != title &&
        cycloneDisplayName(cwaName: cwaName, name: name) != null;
    final intensity = typhoonIntensityFromWind(data.wind);

    // The name is the sheet's title — bold and compact, never display-grade:
    // a long CWA name must not wrap the hero or squeeze the badges out.
    final nameStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.15,
      letterSpacing: -0.3,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.6),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.cyclone, color: colors.primary, size: 24),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: nameStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (showEng)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      engName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        letterSpacing: 0.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (serialBadge != null) ...[
              TyphoonSerialBadge(label: serialBadge),
              if (intensity != null) const SizedBox(height: AppSpacing.xs),
            ],
            if (intensity != null) TyphoonIntensityChip(intensity: intensity),
          ],
        ),
      ],
    );
  }

  /// The pills that pick a storm when several are active, and the time of the
  /// bulletin.
  Widget _pickerRow({
    required List<({String key, String label})> options,
    required DateTime? dataTime,
    required ThemeData theme,
    required AppLocalizations l10n,
  }) {
    final layer = widget.layer;
    final colors = theme.colorScheme;
    final selectedKey = layer.selectedCycloneKey.value;
    final multi = options.length > 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: multi
              ? Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final o in options)
                      SelectablePill(
                        label: o.label,
                        selected: o.key == selectedKey,
                        onTap: () => layer.selectCyclone(o.key),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        if (dataTime != null)
          Text(
            l10n.typhoonDataTime(
              '${dataTime.month.toString().padLeft(2, '0')}/'
              '${dataTime.day.toString().padLeft(2, '0')} '
              '${dataTime.hour.toString().padLeft(2, '0')}:'
              '${dataTime.minute.toString().padLeft(2, '0')}',
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.end,
          ),
      ],
    );
  }

  /// Every storm the picker offers: those with a track, or the index's when no
  /// track has arrived.
  List<({String key, String label})> _cycloneOptions(AppLocalizations l10n) {
    final layer = widget.layer;
    ({String key, String label}) optionOf({
      String? name,
      String? cwaName,
      String? tyNo,
      String? tdNo,
    }) {
      final spec = cycloneTitleSpec(
        name: name,
        cwaName: cwaName,
        tyNo: tyNo,
        tdNo: tdNo,
      );
      final label =
          spec.displayName ??
          (spec.number == null
              ? l10n.typhoonIntensityTd
              : l10n.typhoonTdNo(spec.number!));
      return (
        key: cycloneKeyOf(name: name, cwaName: cwaName, tdNo: tdNo),
        label: label,
      );
    }

    return <({String key, String label})>[
      for (final t in layer.track.value?.cyclones ?? const <TyphoonTrack>[])
        optionOf(name: t.name, cwaName: t.cwaName, tyNo: t.tyNo, tdNo: t.tdNo),
      if ((layer.track.value?.cyclones ?? const []).isEmpty)
        for (final c in layer.activeCyclones)
          optionOf(
            name: c.name,
            cwaName: c.cwaName,
            tyNo: c.tyNo,
            tdNo: c.tdNo,
          ),
    ];
  }

  /// A bulletin's Unix [second] as Taipei wall time.
  static DateTime? _bulletinTime(int? second) => second == null
      ? null
      : AppTime.taipei(
          DateTime.fromMillisecondsSinceEpoch(second * 1000, isUtc: true),
        );
}
