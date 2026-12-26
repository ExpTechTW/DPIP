/// The way back from a township set by hand to the automatic location.
library;

import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Sets the location source back to automatic and says so in a snackbar.
Future<void> switchToAutoLocation(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = AppLocalizations.of(context).locationModeSwitchedToAuto;
  await context.read<LocationMode>().setAuto();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
