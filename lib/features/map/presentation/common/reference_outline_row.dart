/// The overlay-menu rows for the reference lines a weather raster can have
/// redrawn over it — the same four toggles on every menu that offers them.
library;

import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/map/map_menu_toggle_row.dart';
import 'package:material_ui/material_ui.dart';

/// A line that says where something is, not what the weather there is.
enum ReferenceOutline { global, scanRange, county, town }

/// The toggle for [outline].
///
/// It is worded for the radar unless [hint] says what the line is for on
/// another layer.
MapMenuToggleRow referenceOutlineRow(
  AppLocalizations l10n,
  ReferenceOutline outline, {
  required bool shown,
  required ValueChanged<bool> onChanged,
  String? hint,
}) {
  final (icon, title, subtitle, tooltip) = switch (outline) {
    ReferenceOutline.global => (
      Icons.public_outlined,
      l10n.radarGlobalOutline,
      l10n.radarGlobalOutlineHint,
      l10n.radarGlobalOutlineHint,
    ),
    ReferenceOutline.scanRange => (
      Icons.crop_free_outlined,
      l10n.radarScanRange,
      l10n.radarScanRangeHint,
      l10n.radarScanRangeSubtitle,
    ),
    ReferenceOutline.county => (
      Icons.map_outlined,
      l10n.radarCountyOutline,
      l10n.radarCountyOutlineHint,
      l10n.radarCountyOutlineSubtitle,
    ),
    ReferenceOutline.town => (
      Icons.grid_on_outlined,
      l10n.radarTownOutline,
      l10n.radarTownOutlineHint,
      l10n.radarTownOutlineSubtitle,
    ),
  };
  return MapMenuToggleRow(
    selected: shown,
    icon: icon,
    title: title,
    subtitle: hint ?? subtitle,
    tooltip: hint ?? tooltip,
    onTap: () => onChanged(!shown),
  );
}
