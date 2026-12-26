/// The sheet body for a shelter.
library;

import 'package:dpip/features/disaster_map/domain/shelter_detail.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/dpm_detail_view.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/maps_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A shelter: its capacity and what it is fit for.
class ShelterDetailBody extends StatelessWidget {
  const ShelterDetailBody({
    super.key,
    required this.accent,
    required this.detail,
    required this.previewName,
    required this.previewPlace,
    required this.onClose,
  });

  final Color accent;
  final ValueListenable<ShelterDetail?> detail;
  final ValueListenable<String?> previewName;
  final ValueListenable<String?> previewPlace;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<ShelterDetail?>(
      valueListenable: detail,
      builder: (context, d, _) {
        final name = d?.name ?? previewName.value ?? l10n.mapLayerShelter;
        final place = d?.address ?? previewPlace.value ?? '';
        return DpmDetailView(
          accent: accent,
          icon: Icons.home_work,
          name: name,
          place: place,
          onClose: onClose,
          mapsTarget: d == null
              ? null
              : MapLaunchTarget(lat: d.lat, lng: d.lng, label: d.name),
          body: d == null
              ? [DpmDetailLoading()]
              : [
                  DpmDetailRow(
                    icon: Icons.groups_outlined,
                    label: l10n.shelterCapacityLabel,
                    value: l10n.shelterCapacityValue(d.capacity),
                    emphasized: true,
                  ),
                  DpmDetailDivider(),
                  DpmDetailRow(
                    icon: Icons.category_outlined,
                    label: l10n.shelterCategoryLabel,
                    value: d.category.join(', '),
                  ),
                  DpmDetailRow(
                    icon: Icons.home_outlined,
                    label: l10n.shelterIndoorLabel,
                    value: d.indoor ? l10n.dpmYes : l10n.dpmNo,
                  ),
                  DpmDetailRow(
                    icon: Icons.park_outlined,
                    label: l10n.shelterOutdoorLabel,
                    value: d.outdoor ? l10n.dpmYes : l10n.dpmNo,
                  ),
                  DpmDetailRow(
                    icon: Icons.favorite_outline,
                    label: l10n.shelterVulnerableOkLabel,
                    value: d.vulnerableOk ? l10n.dpmYes : l10n.dpmNo,
                  ),
                ],
        );
      },
    );
  }
}
