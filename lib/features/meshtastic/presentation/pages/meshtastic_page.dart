/// The LoRa mesh (Meshtastic) page — a chat surface over the attached radio.
///
/// Laid out message-first, like any messaging screen: the log fills the page,
/// the composer is pinned to the bottom, and everything else (radio picker,
/// node list) opens in a sheet from the app bar. State lives in
/// [MeshChatController] in the provider tree, so leaving the page neither stops
/// reception nor drops the log.
library;

import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_alerts.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/platform/device/screen_wake.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/chat/mesh_channel_picker.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/chat/mesh_composer.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/chat/mesh_message_log.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_connection_banner.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_overflow_menu.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_radio_strip.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_node_list_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MeshtasticPage extends StatefulWidget {
  const MeshtasticPage({super.key});

  @override
  State<MeshtasticPage> createState() => _MeshtasticPageState();
}

class _MeshtasticPageState extends State<MeshtasticPage> {
  /// Which channel is being read and written, once the user has picked one.
  ///
  /// Deliberately **not** persisted and not remembered across visits: DPIP is
  /// the channel this app exists for, so every entry starts there and a
  /// detour to another channel lasts only as long as the visit.
  int? _channel;

  /// Held rather than looked up in [dispose]: by then the element is
  /// deactivated and reaching for an ancestor throws.
  MeshAlerts? _alerts;
  MeshChatController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _alerts = context.read<MeshAlerts>();
    _controller = context.read<MeshChatController>();
  }

  @override
  void dispose() {
    // Nothing on screen any more, so every channel is worth announcing again
    // and unread accrues for all of them.
    _alerts?.setVisibleChannel(null);
    _controller?.markVisible(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<MeshChatController>();
    final link = context.watch<MeshLink>();
    final service = context.read<MeshtasticService>();
    final status = link.status;

    // Channels come from two places, because either can be missing: the radio
    // knows the table but only while connected, and the stored log knows which
    // channels actually carry history. Their union is what the user can pick
    // from — so a disconnected app still offers every conversation it holds
    // instead of collapsing them into one list.
    final dpipIndex = link.lastKnownDpipChannel;
    final channels = _channelOptions(
      remembered: controller.channelNames,
      fromRadio: service.channels,
      fromLog: controller.messageCountsByChannel.keys,
    );
    // Falls back through: the user's pick → the DPIP channel → the first
    // option. Re-derived on every build, so a channel that disappears (a
    // different radio, a rewritten table) can't leave the page pointing at a
    // slot that no longer exists.
    final int selected;
    if (channels.any((c) => c.index == _channel)) {
      selected = _channel!;
    } else if (channels.any((c) => c.index == dpipIndex)) {
      selected = dpipIndex!;
    } else {
      selected = channels.isEmpty ? 0 : channels.first.index;
    }

    // A message arriving in the conversation the user is reading is not news;
    // anything else still is. The same visibility drives the read state: the
    // open conversation's dot clears and its read position advances — after
    // this frame, because clearing a dot notifies and a notify mid-build
    // throws.
    context.read<MeshAlerts>().setVisibleChannel(selected);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.markVisible(selected);
    });

    // The screen stays awake while a radio is connected: a conversation you
    // are watching for a reply is exactly the case where the display timing
    // out costs you the thing you were waiting for. With nothing connected no
    // reply can arrive, so the hold would be pure battery — the page already
    // watches MeshLink, so the flag follows every connection transition.
    return ScreenWakeScope(
      enabled: link.isConnected,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.meshtasticTitle),
              Text(
                _statusLabel(l10n, status),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: l10n.meshtasticNodes,
              onPressed: () => showMeshNodeListSheet(context),
              icon: Badge(
                isLabelVisible:
                    context.select<MeshNodeStore, int>((s) => s.count) > 0,
                label: Text(
                  '${context.select<MeshNodeStore, int>((s) => s.count)}',
                ),
                child: const Icon(Icons.hub_outlined),
              ),
            ),
            MeshOverflowMenu(
              controller: controller,
              link: link,
              alerts: context.watch<MeshAlerts>(),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              MeshConnectionBanner(link: link),
              MeshRadioStrip(link: link),
              if (channels.length > 1)
                MeshChannelPicker(
                  channels: channels,
                  selected: selected,
                  dpipIndex: dpipIndex,
                  unread: controller.unreadByChannel,
                  radio: service.radioInfo,
                  onSelected: (index) => setState(() => _channel = index),
                ),
              Expanded(
                child: MeshMessageLog(
                  controller: controller,
                  channel: selected,
                ),
              ),
              MeshComposer(controller: controller, channel: selected),
            ],
          ),
        ),
      ),
    );
  }

  /// Every channel worth offering, index-ordered: the radio's enabled slots,
  /// plus any channel the stored log holds messages for.
  ///
  /// A channel the radio has not reported takes the name it was last seen
  /// with ([remembered]); only a channel that has never been named falls back
  /// to its slot number. The live table still wins where it exists — a channel
  /// renamed on the radio must not keep showing its old name.
  List<MeshChannel> _channelOptions({
    required Map<int, String> remembered,
    required List<MeshChannel> fromRadio,
    required Iterable<int> fromLog,
  }) {
    final byIndex = <int, MeshChannel>{
      for (final channel in fromRadio)
        if (channel.enabled)
          channel.index: channel.name.isNotEmpty
              ? channel
              // Connected, but this slot has no name of its own: the remembered
              // one still beats a slot number.
              : MeshChannel(
                  index: channel.index,
                  name: remembered[channel.index] ?? '',
                  psk: channel.psk,
                  enabled: channel.enabled,
                ),
    };
    for (final index in fromLog) {
      // A row written before the channel-hash guard can carry a hash (242,
      // 92, …) where an index belongs; offering it would synthesise a
      // phantom CH242 conversation. The store prunes them — this keeps one
      // from surfacing in the session that still has old rows in memory.
      if (!isMeshChannelIndex(index)) continue;
      byIndex.putIfAbsent(
        index,
        () => MeshChannel(
          index: index,
          name: remembered[index] ?? '',
          psk: const [],
          enabled: true,
        ),
      );
    }
    return byIndex.values.toList()..sort((a, b) => a.index.compareTo(b.index));
  }

  String _statusLabel(AppLocalizations l10n, MeshConnectionStatus status) {
    final label = switch (status.state) {
      MeshConnectionState.disconnected => l10n.meshtasticStateDisconnected,
      MeshConnectionState.connecting => l10n.meshtasticStateConnecting,
      MeshConnectionState.configuring => l10n.meshtasticStateConfiguring,
      MeshConnectionState.connected => l10n.meshtasticStateConnected,
      MeshConnectionState.error => l10n.meshtasticStateError,
    };
    final name = status.deviceName;
    return name == null || name.isEmpty ? label : '$label · $name';
  }
}
