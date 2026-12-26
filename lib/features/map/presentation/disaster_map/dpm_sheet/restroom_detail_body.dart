/// The sheet body for a public restroom.
library;

import 'package:dpip/features/disaster_map/domain/restroom_detail.dart';
import 'package:dpip/features/map/presentation/disaster_map/disaster_map_layer.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/dpm_detail_view.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/maps_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A public restroom: its kind, its venue and its grade.
class RestroomDetailBody extends StatelessWidget {
  const RestroomDetailBody({
    super.key,
    required this.accent,
    required this.detail,
    required this.previewName,
    required this.previewPlace,
    required this.onClose,
  });

  final Color accent;
  final ValueListenable<RestroomDetail?> detail;
  final ValueListenable<String?> previewName;
  final ValueListenable<String?> previewPlace;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<RestroomDetail?>(
      valueListenable: detail,
      builder: (context, d, _) {
        final name = d?.name ?? previewName.value ?? l10n.mapLayerRestroom;
        final place = d?.address ?? previewPlace.value ?? '';
        return DpmDetailView(
          accent: accent,
          icon: Icons.wc,
          name: name,
          place: place,
          onClose: onClose,
          mapsTarget: d == null
              ? null
              : MapLaunchTarget(
                  lat: d.latitude,
                  lng: d.longitude,
                  label: d.name,
                ),
          body: d == null
              ? [DpmDetailLoading()]
              : [
                  DpmDetailRow(
                    icon: Icons.wc_outlined,
                    label: l10n.restroomTypeLabel,
                    value: DisasterMapLayer.restroomTypeLabel(l10n, d.type),
                  ),
                  DpmDetailRow(
                    icon: Icons.category_outlined,
                    label: l10n.restroomCategoryLabel,
                    value: _restroomCategoryLabel(l10n, d.type2),
                  ),
                  DpmDetailDivider(),
                  DpmDetailRow(
                    icon: Icons.star_outline,
                    label: l10n.restroomGradeLabel,
                    value: _restroomGrade(l10n, d.typegrade),
                    emphasized: true,
                  ),
                ],
        );
      },
    );
  }

  static String _restroomGrade(AppLocalizations l10n, int grade) =>
      switch (grade) {
        3 => l10n.restroomGradeExcellent,
        2 => l10n.restroomGradeGood,
        1 => l10n.restroomGradeAverage,
        -1 => l10n.restroomGradePoor,
        _ => '',
      };
}

/// Restroom venue-category label for a `type2` code.
String _restroomCategoryLabel(AppLocalizations l10n, int type2) =>
    switch (type2) {
      1 => l10n.restroomCategoryTransport,
      2 => l10n.restroomCategoryPark,
      3 => l10n.restroomCategoryCommercial,
      4 => l10n.restroomCategoryReligious,
      5 => l10n.restroomCategoryCultural,
      6 => l10n.restroomCategoryGovernment,
      7 => l10n.restroomCategoryWelfare,
      8 => l10n.restroomCategoryTourist,
      9 => l10n.restroomCategoryLeisure,
      10 => l10n.restroomCategoryOther,
      _ => '',
    };
