/// The row of one push channel in the notification settings.
library;

import 'package:dpip/core/notifications/channels/alert_volumes.dart';
import 'package:dpip/features/notification/domain/notify_settings.dart';
import 'package:dpip/features/notification/presentation/notify_controller.dart';
import 'package:dpip/features/notification/presentation/notify_labels.dart';
import 'package:dpip/features/notification/presentation/pages/notify_page/notify_option_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One channel row — its title, current selection, the volume its alerts
/// play on (Android), and (while a save is in flight) a spinner. Tapping opens
/// the option sheet.
class NotifyChannelTile extends StatelessWidget {
  const NotifyChannelTile({
    super.key,
    required this.controller,
    required this.channel,
  });

  final NotifyController controller;
  final NotifyChannel channel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = controller.settings!;
    final saving = controller.saving == channel;
    // Locked during a preset too: its writes share this token's rate limit,
    // and a row changed mid-preset would be overwritten a moment later.
    final busy = controller.busy;
    final volumes = context.watch<AlertVolumes>();
    final option = notifyOptionLabel(settings.kindOf(channel), l10n);

    return ListTile(
      leading: Icon(notifyChannelIcon(channel)),
      title: Text(notifyChannelTitle(channel, l10n)),
      subtitle: Text(
        volumes.applies
            ? l10n.notifyOptionWithVolume(
                option,
                notifyVolumeLabel(
                  NotifyVolumeChoice.of(volumes, channel).current,
                  l10n,
                ),
              )
            : option,
      ),
      trailing: saving
          ? const InlineLoading(size: 20)
          : const Icon(Icons.chevron_right),
      enabled: !busy,
      onTap: () => _edit(context),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final current = controller.settings!.optionOf(channel);
    final volumes = context.read<AlertVolumes>();

    final picked = await showModalBottomSheet<NotifyPick>(
      context: context,
      showDragHandle: true,
      builder: (_) => NotifyOptionSheet(
        channel: channel,
        current: current,
        volume: volumes.applies
            ? NotifyVolumeChoice.of(volumes, channel)
            : null,
      ),
    );
    final int chosen;
    switch (picked) {
      case null:
        return;
      case NotifyVolumePick(:final usage):
        // On this phone only: nothing to send, nothing that can fail visibly.
        await volumes.choose(notifyVolumeCategory(channel), usage);
        return;
      case NotifyOptionPick(:final index):
        chosen = index;
    }

    final ok = await controller.setChannel(channel, chosen);
    if (!ok && context.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.notifySetFailed)));
    }
  }
}
