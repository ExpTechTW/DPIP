/// One node in the mesh node sheet: its name, its state, the trace action, its
/// readings, its position and its trends.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/a11y/color_vision.dart';
import 'package:dpip/core/meshtastic/domain/mesh_node.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/map/presentation/mesh/mesh_trace_controller.dart';
import 'package:dpip/features/map/presentation/mesh/node_sheet/mesh_node_trends.dart';
import 'package:dpip/features/map/presentation/mesh/node_sheet/mesh_trace_row.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Everything the sheet says about the tapped [node], most important first.
class MeshNodeDetail extends StatelessWidget {
  const MeshNodeDetail({
    super.key,
    required this.node,
    required this.store,
    required this.online,
    required this.routeState,
    required this.connected,
    required this.traceCooldown,
    required this.onTraceRoute,
    required this.onClose,
  });

  final MeshNode node;
  final MeshNodeStore store;
  final bool online;
  final ValueListenable<MeshRouteState> routeState;

  /// Whether the radio is attached. A probe rides that link, so without it the
  /// button is disabled rather than offered and then failed.
  final ValueListenable<bool> connected;

  /// Seconds until the radio will accept another probe; 0 when free.
  final ValueListenable<int> traceCooldown;

  final ValueChanged<int> onTraceRoute;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.sm,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _identity(context),
          const SizedBox(height: AppSpacing.md),

          _status(context),
          const SizedBox(height: AppSpacing.lg),

          // 2.5 Trace — the one action this sheet offers: ask the mesh how
          //    this node is reached. The dashed answer draws on the map.
          MeshTraceRow(
            connected: connected,
            traceCooldown: traceCooldown,
            nodeNum: node.num,
            routeState: routeState,
            onTraceRoute: onTraceRoute,
          ),
          const SizedBox(height: AppSpacing.lg),

          _readings(context),

          // 4. Position last — the least-read line, so it does not compete.
          if (node.latitude != null && node.longitude != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _position(context),
          ],

          // 5. Trends — the last hour of this node's own telemetry, so SNR
          //    and battery read as a story rather than a single number.
          meshNodeTrends(node: node, store: store, online: online),
        ],
      ),
    );
  }

  /// 1. Identity — the name at title weight, its id beneath at label weight.
  /// One thing to read first, not five things at once.
  Widget _identity(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                node.displayName.isEmpty
                    // l10n-ignore: node id fallback
                    ? '0x${node.num.toRadixString(16)}'
                    : node.displayName,
                style: theme.textTheme.titleLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                // l10n-ignore: node id in the hex form the mesh uses
                '!${node.num.toRadixString(16)}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close),
          tooltip: l10n.commonClose,
        ),
      ],
    );
  }

  /// 2. State — chips, because these are categories, not measurements.
  Widget _status(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _StatusChip(
          icon: online ? Icons.circle : Icons.circle_outlined,
          label: online ? l10n.meshtasticOnline : l10n.meshtasticSilent,
          tone: online ? colors.primary : colors.outline,
        ),
        if (node.viaMqtt)
          _StatusChip(
            icon: Icons.cloud_outlined,
            label: l10n.meshtasticViaMqtt,
            tone: const Color(0xFF7E57C2).vision,
          ),
        // How far, for free — the radio derives it from the plaintext
        // header of packets it already heard. Absent rather than "0"
        // when unknown: a node whose firmware predates the field, or one
        // reached only over MQTT, has no hop distance, and rendering
        // that as "direct" would claim reach nobody measured.
        if (node.hopsAway != null)
          _StatusChip(
            icon: node.hopsAway == 0
                ? Icons.wifi_tethering
                : Icons.multiple_stop,
            label: node.hopsAway == 0
                ? l10n.meshtasticDirect
                : l10n.meshtasticHopsAway(node.hopsAway!),
            tone: node.hopsAway == 0 ? colors.primary : colors.tertiary,
          ),
      ],
    );
  }

  /// 3. Readings — the numbers, given room to be read as numbers.
  Widget _readings(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        if (node.batteryLevel != null)
          _Metric(
            icon: node.batteryLevel! > 100
                ? Icons.power_outlined
                : Icons.battery_std_outlined,
            label: l10n.meshtasticBattery,
            value: node.batteryLevel! > 100
                ? l10n.meshtasticExternalPower
                // l10n-ignore: percentage readout
                : '${node.batteryLevel}%',
          ),
        if (node.snr != 0)
          _Metric(
            icon: Icons.network_check_outlined,
            // l10n-ignore: signal-to-noise label
            label: 'SNR',
            // l10n-ignore: decibel readout
            value: '${node.snr.toStringAsFixed(1)} dB',
          ),
        if (node.lastHeard != null)
          _Metric(
            icon: Icons.schedule_outlined,
            label: l10n.meshtasticLastHeard,
            value: _relative(node.lastHeard!),
          ),
      ],
    );
  }

  /// 4. Position — the node's coordinates and how far it is from this radio.
  Widget _position(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Icon(Icons.place_outlined, size: 16, color: colors.onSurfaceVariant),
        const SizedBox(width: AppSpacing.sm),
        Text(
          // l10n-ignore: coordinates
          '${node.latitude!.toStringAsFixed(4)}, '
          '${node.longitude!.toStringAsFixed(4)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (store.distanceToMyRadioKm(node) != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(
            Icons.near_me_outlined,
            size: 14,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '${l10n.meshtasticDistance} '
            // l10n-ignore: metric distance readout
            '${_formatKm(store.distanceToMyRadioKm(node)!)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }

  // l10n-ignore: compact distance readout
  String _formatKm(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    if (km < 100) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  // l10n-ignore: compact age readout
  String _relative(DateTime at) {
    // Same calibrated clock the store stamped the sample with — a wall clock
    // here and AppTime there would disagree by whatever the device clock has
    // drifted (or been set to), which is exactly the discrepancy that makes an
    // age readout lie.
    final age = AppTime.utc.toLocal().difference(at);
    if (age.inMinutes < 1) return 'now';
    if (age.inMinutes < 60) return '${age.inMinutes}m';
    if (age.inHours < 24) return '${age.inHours}h';
    return '${age.inDays}d';
  }
}

/// A category, not a number — so it wears a chip rather than a value slot.
class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.small,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: tone),
          const SizedBox(width: AppSpacing.sm),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

/// One reading: the value large, its name small underneath — the number is
/// what the user came for, the label only says which number it is.
class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colors.onSurfaceVariant),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
