import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_device_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A slim strip above the log carrying whatever the connection needs from the
/// user right now. Nothing is shown once the radio is connected — the app bar
/// already names it.
class MeshConnectionBanner extends StatelessWidget {
  const MeshConnectionBanner({super.key, required this.link});

  final MeshLink link;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final status = link.status;
    if (status.state == MeshConnectionState.connected) {
      return const SizedBox.shrink();
    }

    // A pending reconnect is "busy" too: the link is coming back on its own,
    // so the user is told to wait rather than offered a scan they don't need.
    final busy =
        status.state == MeshConnectionState.connecting ||
        status.state == MeshConnectionState.configuring ||
        link.reconnecting;
    final failed = status.state == MeshConnectionState.error;
    final background = failed
        ? colors.errorContainer
        : busy
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final foreground = failed
        ? colors.onErrorContainer
        : busy
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    final message = failed
        ? (status.errorMessage ?? l10n.meshtasticStateError)
        : busy
        ? switch (status.state) {
            MeshConnectionState.configuring => l10n.meshtasticStateConfiguring,
            MeshConnectionState.connecting => l10n.meshtasticStateConnecting,
            _ => l10n.meshtasticReconnecting,
          }
        : l10n.meshtasticNotConnected;

    return Material(
      color: background,
      child: Column(
        children: [
          if (busy) LinearProgressIndicator(color: colors.primary),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  failed
                      ? Icons.error_outline
                      : busy
                      ? Icons.bluetooth_searching_outlined
                      : Icons.bluetooth_disabled_outlined,
                  size: 18,
                  color: foreground,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: foreground),
                  ),
                ),
                if (!busy)
                  TextButton(
                    onPressed: () => unawaited(showMeshDeviceSheet(context)),
                    child: Text(l10n.meshtasticScan),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
