import 'dart:async';

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/dpip_mesh.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_confirm_dialog.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_readouts.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_toast.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_radio_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/second_ticker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The strip under the app bar: proof the link is alive, plus what DPIP needs
/// from the radio. Tapping it opens the full radio panel.
///
/// A working mesh link is mostly silent — between events nothing on screen
/// separates "connected and listening" from "died ten minutes ago". So the top
/// row is deliberately *live*: a pulse on every received packet, running
/// counters, and how long ago the last packet arrived.
class MeshRadioStrip extends StatefulWidget {
  const MeshRadioStrip({super.key, required this.link});

  final MeshLink link;

  @override
  State<MeshRadioStrip> createState() => _MeshRadioStripState();
}

class _MeshRadioStripState extends State<MeshRadioStrip> with SecondTicker {
  /// Runs the 1 Hz tick **only while there is a link** and the strip can be
  /// seen.
  ///
  /// The "last packet Ns ago" readout has to age on its own — without a tick it
  /// would freeze at whatever it said when the last packet arrived, which is
  /// exactly the reassurance-without-evidence this strip exists to avoid. But
  /// the strip renders nothing when disconnected, so ticking then would rebuild
  /// a hidden widget once a second forever (and never let a widget test settle).
  /// The [TickerMode] half is the same gate the EEW countdown uses: this page
  /// stays mounted behind whichever tab the user switches to, and a bare
  /// `Timer` would keep rebuilding it there; [SecondTicker] also stops it while
  /// the app is backgrounded.
  @override
  bool get secondTickerActive =>
      widget.link.isConnected && TickerMode.valuesOf(context).enabled;

  @override
  void didUpdateWidget(MeshRadioStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncSecondTicker();
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    if (!link.isConnected) return const SizedBox.shrink();
    final service = context.read<MeshtasticService>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: colors.surfaceContainerLow,
      child: InkWell(
        onTap: () => showMeshRadioSheet(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder<MeshTraffic>(
                initialData: service.traffic,
                stream: service.trafficStream,
                builder: (context, snapshot) => _VitalsRow(
                  traffic: snapshot.data ?? const MeshTraffic(),
                  radio: service.radioInfo,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              _DpipRow(link: link),
            ],
          ),
        ),
      ),
    );
  }
}

/// Heartbeat, packet counters and battery — the always-on vitals.
class _VitalsRow extends StatelessWidget {
  const _VitalsRow({required this.traffic, required this.radio});

  final MeshTraffic traffic;
  final MeshRadioInfo? radio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final battery = radio?.batteryPercent;

    return Row(
      children: [
        _Heartbeat(lastRx: traffic.lastRx),
        const SizedBox(width: AppSpacing.sm),
        // l10n-ignore: counters and units, not prose
        Text('↓ ${traffic.rxPackets}', style: style),
        const SizedBox(width: AppSpacing.md),
        // l10n-ignore: counters and units, not prose
        Text('↑ ${traffic.txPackets}', style: style),
        const SizedBox(width: AppSpacing.md),
        Text(meshSinceLabel(traffic.lastRx), style: style),
        const Spacer(),
        if (battery != null) ...[
          Icon(
            radio!.isPluggedIn ? Icons.power_outlined : _batteryIcon(battery),
            size: 16,
            color: !radio!.isPluggedIn && battery <= 20
                ? colors.error
                : colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.xs),
          // l10n-ignore: percentage readout, not prose
          Text(radio!.isPluggedIn ? 'DC' : '$battery%', style: style),
          const SizedBox(width: AppSpacing.sm),
        ],
        Icon(Icons.chevron_right, size: 18, color: colors.onSurfaceVariant),
      ],
    );
  }

  IconData _batteryIcon(int percent) => switch (percent) {
    >= 80 => Icons.battery_full_outlined,
    >= 50 => Icons.battery_5_bar_outlined,
    >= 20 => Icons.battery_3_bar_outlined,
    _ => Icons.battery_1_bar_outlined,
  };
}

/// A dot that pulses once per received packet and fades as the link goes quiet.
///
/// The colour is the honest part: it is driven by how long ago the last packet
/// arrived, so a link that stopped delivering goes grey by itself instead of
/// sitting there looking connected.
class _Heartbeat extends StatefulWidget {
  const _Heartbeat({required this.lastRx});

  final DateTime? lastRx;

  @override
  State<_Heartbeat> createState() => _HeartbeatState();
}

class _HeartbeatState extends State<_Heartbeat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
  );

  @override
  void didUpdateWidget(_Heartbeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lastRx != oldWidget.lastRx) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final age = widget.lastRx == null
        ? null
        : AppTime.utc.toLocal().difference(widget.lastRx!);
    final color = switch (age) {
      null => colors.outline,
      final a when a < const Duration(minutes: 2) => colors.primary,
      final a when a < const Duration(minutes: 15) => colors.tertiary,
      _ => colors.outline,
    };
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        // One outward ring per packet, over a dot that stays put.
        final t = _pulse.value;
        return SizedBox.square(
          dimension: 16,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_pulse.isAnimating)
                Container(
                  width: 6 + 10 * t,
                  height: 6 + 10 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: (1 - t) * 0.4),
                  ),
                ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What DPIP needs from the radio: the private channel its disaster payloads
/// travel on, and the LoRa region that decides who can hear them.
class _DpipRow extends StatelessWidget {
  const _DpipRow({required this.link});

  final MeshLink link;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final (IconData icon, String label, bool warn) = switch (link.provision) {
      MeshProvisionState.working => (
        Icons.hourglass_empty,
        l10n.meshtasticChannelWorking,
        false,
      ),
      MeshProvisionState.ready => (
        Icons.verified_outlined,
        // l10n-ignore: channel name and index, not prose
        '${l10n.meshtasticChannelReady} · ${DpipMeshChannel.name} '
            'CH${link.dpipChannel}',
        false,
      ),
      MeshProvisionState.noFreeSlot => (
        Icons.warning_amber_outlined,
        l10n.meshtasticChannelNoSlot,
        true,
      ),
      MeshProvisionState.conflict => (
        Icons.warning_amber_outlined,
        link.provisionError ?? l10n.meshtasticChannelFailed,
        true,
      ),
      MeshProvisionState.failed => (
        Icons.error_outline,
        link.provisionError ?? l10n.meshtasticChannelFailed,
        true,
      ),
      MeshProvisionState.idle => (
        Icons.hourglass_empty,
        l10n.meshtasticChannelWorking,
        false,
      ),
    };
    final mismatch = link.regionState == MeshRegionState.mismatch;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: warn ? colors.error : colors.primary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: warn ? colors.error : colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        if (mismatch)
          Row(
            children: [
              Icon(Icons.public_outlined, size: 16, color: colors.error),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.meshtasticRegionMismatch(link.region ?? ''),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.error,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => unawaited(_confirmRegion(context, link)),
                child: Text(l10n.meshtasticRegionSwitch),
              ),
            ],
          ),
      ],
    );
  }

  /// The region change reboots the radio and moves *all* of its traffic, so it
  /// never happens without a yes.
  Future<void> _confirmRegion(BuildContext context, MeshLink link) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMeshConfirmDialog(
      context,
      icon: Icons.public_outlined,
      title: l10n.meshtasticRegionSwitch,
      body: l10n.meshtasticRegionConfirm,
      confirmLabel: l10n.meshtasticRegionSwitch,
    );
    if (confirmed != true) return;
    final failure = await link.applyRegion();
    if (failure != null && context.mounted) meshToast(context, failure);
  }
}
