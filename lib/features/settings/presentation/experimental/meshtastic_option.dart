/// The switch that shows the LoRa mesh (Meshtastic) surfaces, as an
/// Experimental features option.
library;

import 'package:dpip/core/settings/experimental_settings.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Turns the mesh entry in More, its route, and the map layer on or off.
///
/// Off by default — see `ExperimentalSettings.meshtasticEnabled`. Turning it
/// **on** goes through a warning first: what it opens is a working but not yet
/// finished transport (BLE pairing, channel provisioning, node telemetry), and
/// the app promised it would not hand somebody a half-built radio feature
/// without saying so. Turning it off is immediate; there is nothing to warn
/// about when the thing disappearing is the risky part.
class MeshtasticOption extends StatelessWidget {
  const MeshtasticOption({super.key});

  Future<void> _onChanged(BuildContext context, bool value) async {
    final settings = context.read<ExperimentalSettings>();
    if (!value) {
      await settings.setMeshtasticEnabled(false);
      return;
    }

    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(l10n.experimentalMeshtasticWarningTitle),
        content: Text(l10n.experimentalMeshtasticWarningBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.experimentalMeshtasticWarningConfirm),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await settings.setMeshtasticEnabled(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = context.select<ExperimentalSettings, bool>(
      (s) => s.meshtasticEnabled,
    );
    return SwitchListTile(
      secondary: const Icon(Icons.router_outlined),
      title: Text(l10n.experimentalMeshtastic),
      subtitle: Text(l10n.experimentalMeshtasticSubtitle),
      value: enabled,
      onChanged: (value) => _onChanged(context, value),
    );
  }
}
