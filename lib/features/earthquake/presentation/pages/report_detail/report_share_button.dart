import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_chip_button.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the share sheet. The map's top-right controls and the expanded
/// sheet's header show the same button.
class ReportShareButton extends StatelessWidget {
  const ReportShareButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).reportShareTitle;
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: MapChipButton(
        icon: Icons.share_outlined,
        tooltip: label,
        active: false,
        onTap: onTap,
      ),
    );
  }
}
