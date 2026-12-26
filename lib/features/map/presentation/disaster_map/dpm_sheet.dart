/// Collapsible detail sheet for a tapped point on the disaster-prevention map
/// (AED / restroom / shelter) — same detent mechanics as the station / typhoon
/// panels. The body adapts to whichever sub-layer is selected.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/disaster_map/domain/aed_detail.dart';
import 'package:dpip/features/disaster_map/domain/restroom_detail.dart';
import 'package:dpip/features/disaster_map/domain/shelter_detail.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/aed_detail_body.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/restroom_detail_body.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/shelter_detail_body.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sub_layer.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/color_hex.dart';
import 'package:dpip/shared/widgets/sheet/sheet_extent.dart';
import 'package:material_ui/material_ui.dart';

/// Peek / rest / full sheet for DPM detail.
class DpmSheet extends StatefulWidget {
  const DpmSheet({
    super.key,
    required this.aed,
    required this.restroom,
    required this.shelter,
    required this.onClose,
  });

  final DpmSubLayer<AedDetail> aed;
  final DpmSubLayer<RestroomDetail> restroom;
  final DpmSubLayer<ShelterDetail> shelter;
  final VoidCallback onClose;

  static const double peekExtent = 0.24;
  static const double _rest = 0.42;
  static const double _expanded = 1.0;

  @override
  State<DpmSheet> createState() => _DpmSheetState();
}

class _DpmSheetState extends State<DpmSheet> {
  final ValueNotifier<double> _extent = ValueNotifier(DpmSheet.peekExtent);
  DpmSubLayerBase? _seededSub;
  int? _seededRevision;
  int? _seededId;

  List<DpmSubLayerBase> get _subs => [
    widget.aed,
    widget.restroom,
    widget.shelter,
  ];

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allState = Listenable.merge([
      for (final s in _subs)
        Listenable.merge([
          s.selectionId,
          s.selectionRevision,
          s.visible,
          for (final f in s.filters.values) f.values,
        ]),
    ]);
    return ListenableBuilder(
      listenable: allState,
      builder: (context, _) {
        DpmSubLayerBase? active;
        for (final s in _subs) {
          if (s.selectionId.value != null) {
            active = s;
            break;
          }
        }
        final selected = active != null;
        final revision = active?.selectionRevision.value ?? 0;
        final selectedId = active?.selectionId.value;
        final initial = selected ? DpmSheet._rest : DpmSheet.peekExtent;
        if (active != _seededSub ||
            revision != _seededRevision ||
            selectedId != _seededId) {
          _seededSub = active;
          _seededRevision = revision;
          _seededId = selectedId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _extent.value = initial;
          });
        }
        return ExtentSheetChrome(
          extent: _extent,
          keyValue: selected ? 'dpm-${active.id}-$revision' : 'dpm-peek',
          initial: initial,
          min: DpmSheet.peekExtent,
          max: DpmSheet._expanded,
          snapSizes: const [DpmSheet._rest],
          content: (context, scrollController) => ListView(
            controller: scrollController,
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewPaddingOf(context).bottom + AppSpacing.md,
            ),
            children: [
              SheetGrip(extent: _extent),
              if (!selected) _Hint() else _dispatchBody(context, active!),
            ],
          ),
        );
      },
    );
  }

  Widget _dispatchBody(BuildContext context, DpmSubLayerBase sub) {
    final accent =
        colorFromHexRgb(sub.color) ?? Theme.of(context).colorScheme.primary;
    if (identical(sub, widget.aed)) {
      return AedDetailBody(
        accent: accent,
        detail: widget.aed.detail,
        previewName: widget.aed.previewName,
        previewPlace: widget.aed.previewPlace,
        onClose: widget.onClose,
      );
    }
    if (identical(sub, widget.restroom)) {
      return RestroomDetailBody(
        accent: accent,
        detail: widget.restroom.detail,
        previewName: widget.restroom.previewName,
        previewPlace: widget.restroom.previewPlace,
        onClose: widget.onClose,
      );
    }
    return ShelterDetailBody(
      accent: accent,
      detail: widget.shelter.detail,
      previewName: widget.shelter.previewName,
      previewPlace: widget.shelter.previewPlace,
      onClose: widget.onClose,
    );
  }
}

class _Hint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Text(
        l10n.dpmSheetEmpty,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
