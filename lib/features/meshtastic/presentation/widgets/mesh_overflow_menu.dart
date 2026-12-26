import 'dart:async';

import 'package:dpip/core/meshtastic/mesh_alerts.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_toast.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_device_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// App-bar overflow: connect/disconnect and log housekeeping.
class MeshOverflowMenu extends StatelessWidget {
  const MeshOverflowMenu({
    super.key,
    required this.controller,
    required this.link,
    required this.alerts,
  });

  final MeshChatController controller;
  final MeshLink link;
  final MeshAlerts alerts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => action(),
      // The item builder's context belongs to the menu route, which is already
      // gone by the time `onSelected` runs — every action closes over this
      // widget's context instead.
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => unawaited(showMeshDeviceSheet(context)),
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bluetooth_searching_outlined),
            title: Text(l10n.meshtasticSelectDevice),
          ),
        ),
        PopupMenuItem(
          enabled: link.savedRadioId != null,
          value: () async {
            final failure = await controller.disconnect();
            if (failure != null && context.mounted) meshToast(context, failure);
          },
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bluetooth_disabled_outlined),
            title: Text(l10n.meshtasticDisconnect),
          ),
        ),
        CheckedPopupMenuItem(
          checked: alerts.messagesEnabled,
          value: () => unawaited(
            alerts.setMessagesEnabled(enabled: !alerts.messagesEnabled),
          ),
          child: Text(l10n.meshtasticNotifyMessages),
        ),
        CheckedPopupMenuItem(
          checked: alerts.nodesEnabled,
          value: () =>
              unawaited(alerts.setNodesEnabled(enabled: !alerts.nodesEnabled)),
          child: Text(l10n.meshtasticNotifyNodes),
        ),
        PopupMenuItem(
          enabled: controller.messages.isNotEmpty,
          value: controller.clearMessages,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.meshtasticClearMessages),
          ),
        ),
      ],
    );
  }
}
