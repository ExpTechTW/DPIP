import 'dart:async';

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_confirm_dialog.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_toast.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_sheet_frame.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the radio picker, scanning while it is on screen.
Future<void> showMeshDeviceSheet(BuildContext context) async {
  final controller = context.read<MeshChatController>();
  unawaited(controller.startScan());
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _DeviceSheet(),
  );
  await controller.stopScan();
}

/// Radio picker — scans while open, connects on tap.
class _DeviceSheet extends StatelessWidget {
  const _DeviceSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = context.watch<MeshChatController>();
    final devices = controller.devices;
    final error = controller.scanError;

    return MeshSheetFrame(
      title: l10n.meshtasticSelectDevice,
      trailing: IconButton(
        tooltip: l10n.meshtasticScan,
        onPressed: controller.scanning
            ? null
            : () => unawaited(controller.startScan()),
        icon: const Icon(Icons.refresh),
      ),
      children: [
        if (controller.scanning) const LinearProgressIndicator(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              error,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          )
        else if (devices.isEmpty)
          EmptyView(
            icon: Icons.bluetooth_searching_outlined,
            message: controller.scanning
                ? l10n.meshtasticScanning
                : l10n.meshtasticNoDevices,
          )
        else
          for (final device in devices)
            ListTile(
              leading: const Icon(Icons.router_outlined),
              title: Text(device.name.isEmpty ? device.id : device.name),
              subtitle: Text(
                device.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: controller.connectingId == device.id
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: controller.connectingId != null
                  ? null
                  : () => unawaited(_pick(context, controller, device)),
            ),
      ],
    );
  }
}

/// Connects to [device], asking first when another app already holds it.
///
/// Neither iOS nor Android can evict another app's GATT link — the radio would
/// then be answering two clients that consume each other's packets, so the
/// honest move is to say so and let the user decide.
Future<void> _pick(
  BuildContext context,
  MeshChatController controller,
  MeshDevice device,
) async {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context);
  // Stop scanning before connecting. The picker's scan would otherwise run for
  // the rest of its timeout *through* the connect, and issuing a GATT connect
  // while a scan is active is a classic source of Android's status-133
  // failures.
  await controller.stopScan();
  var failure = await controller.connect(device);

  if (failure == MeshLink.busySentinel) {
    if (!context.mounted) return;
    final force = await showMeshConfirmDialog(
      context,
      icon: Icons.phonelink_off_outlined,
      title: l10n.meshtasticBusyTitle,
      body: l10n.meshtasticBusyBody,
      confirmLabel: l10n.meshtasticConnectAnyway,
    );
    if (force != true) return;
    failure = await controller.connect(device, force: true);
  }

  if (!context.mounted) return;
  if (failure != null) {
    meshToast(context, failure);
    return;
  }
  navigator.pop();
}
