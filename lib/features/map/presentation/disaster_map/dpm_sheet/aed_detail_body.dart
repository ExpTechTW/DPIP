/// The sheet body for an AED.
library;

import 'package:dpip/features/disaster_map/domain/aed_detail.dart';
import 'package:dpip/features/map/presentation/disaster_map/dpm_sheet/dpm_detail_view.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/maps_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// An AED: where it is, when it can be reached, and whom to call.
class AedDetailBody extends StatelessWidget {
  const AedDetailBody({
    super.key,
    required this.accent,
    required this.detail,
    required this.previewName,
    required this.previewPlace,
    required this.onClose,
  });

  final Color accent;
  final ValueListenable<AedDetail?> detail;
  final ValueListenable<String?> previewName;
  final ValueListenable<String?> previewPlace;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<AedDetail?>(
      valueListenable: detail,
      builder: (context, d, _) {
        final name = d?.name ?? previewName.value ?? l10n.mapLayerAed;
        final place = d?.place ?? previewPlace.value ?? '';
        return DpmDetailView(
          accent: accent,
          icon: Icons.medical_services,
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
                    icon: Icons.place_outlined,
                    label: l10n.aedAddress,
                    value: d.address,
                  ),
                  DpmDetailRow(
                    icon: Icons.map_outlined,
                    label: l10n.aedRegion,
                    value: [
                      d.city,
                      d.district,
                    ].where((s) => s.isNotEmpty).join(' '),
                  ),
                  DpmDetailDivider(),
                  DpmDetailRow(
                    icon: Icons.category_outlined,
                    label: l10n.aedCategory,
                    value: d.category,
                  ),
                  DpmDetailRow(
                    icon: Icons.label_outline,
                    label: l10n.aedType,
                    value: d.type,
                  ),
                  DpmDetailRow(
                    icon: Icons.description_outlined,
                    label: l10n.aedPlaceDesc,
                    value: d.placeDesc,
                  ),
                  DpmDetailRow(
                    icon: Icons.notes_outlined,
                    label: l10n.aedDescription,
                    value: d.description,
                  ),
                  DpmDetailDivider(),
                  DpmDetailRow(
                    icon: Icons.schedule_outlined,
                    label: l10n.aedHoursWeekday,
                    value: _hours(d.weekdayStart, d.weekdayEnd),
                  ),
                  DpmDetailRow(
                    icon: Icons.schedule_outlined,
                    label: l10n.aedHoursSaturday,
                    value: _hours(d.saturdayStart, d.saturdayEnd),
                  ),
                  DpmDetailRow(
                    icon: Icons.schedule_outlined,
                    label: l10n.aedHoursSunday,
                    value: _hours(d.sundayStart, d.sundayEnd),
                  ),
                  DpmDetailRow(
                    icon: Icons.info_outline,
                    label: l10n.aedOpenRemark,
                    value: d.openRemark,
                  ),
                  DpmDetailDivider(),
                  DpmDetailRow(
                    icon: Icons.phone_outlined,
                    label: l10n.aedEmergencyPhone,
                    value: d.emergencyPhone,
                    emphasized: true,
                    onTap: () => _dialPhone(context, d.emergencyPhone),
                  ),
                ],
        );
      },
    );
  }

  static void _dialPhone(BuildContext context, String phone) {
    callPhoneNumber(phone).then((opened) {
      if (!opened && context.mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.mapAppCallFailed)));
      }
    });
  }

  static String _hours(String start, String end) {
    if (start.isEmpty && end.isEmpty) return '';
    if (start.isEmpty) return end;
    if (end.isEmpty) return start;
    return '$start – $end';
  }
}
