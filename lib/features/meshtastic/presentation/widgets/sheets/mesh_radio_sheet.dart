import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/data/mesh_store.dart';
import 'package:dpip/core/meshtastic/domain/dpip_mesh.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:dpip/core/meshtastic/domain/meshtastic_service.dart';
import 'package:dpip/core/meshtastic/mesh_link.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_battery_chart.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_chart_section.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_charts.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_ratio_chart.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_readouts.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/sheets/mesh_sheet_frame.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the full radio panel.
Future<void> showMeshRadioSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _RadioSheet(),
    );

/// Everything the attached radio knows about itself, in one place: identity,
/// firmware, power, radio settings, channel table and session traffic.
///
/// Diagnostics, so the values are shown raw — a wrong-looking number here is
/// the point.
class _RadioSheet extends StatelessWidget {
  const _RadioSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = context.read<MeshtasticService>();
    final link = context.watch<MeshLink>();
    final radio = service.radioInfo;

    return MeshSheetFrame(
      title: l10n.meshtasticRadio,
      children: [
        if (radio == null)
          EmptyView(
            icon: Icons.settings_input_antenna_outlined,
            message: l10n.meshtasticNotConnected,
          )
        else ...[
          _InfoSection(
            title: l10n.meshtasticDevice,
            rows: _device(l10n, radio),
          ),
          _InfoSection(title: l10n.meshtasticPower, rows: _power(l10n, radio)),
          _InfoSection(
            title: l10n.meshtasticRadioSettings,
            rows: _lora(l10n, radio, link),
          ),
          // One query feeds both charts — the same day of samples carries
          // utilization and battery.
          FutureBuilder<List<MeshMetricSample>>(
            future: context.read<MeshChatController>().metricsHistory(),
            builder: (context, snapshot) {
              final samples = snapshot.data ?? const <MeshMetricSample>[];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Each chart carries its own window: "has the battery been
                  // draining all day" and "did the error rate spike just now"
                  // are different questions, and a reader comparing two of
                  // them wants to hold one steady while moving the other.
                  MeshChartSection(
                    title: l10n.meshtasticUtilization,
                    samples: samples,
                    builder: (windowed) =>
                        MeshUtilizationChart(samples: windowed),
                  ),
                  MeshChartSection(
                    title: l10n.meshtasticBatteryHistory,
                    samples: samples,
                    builder: (windowed) => MeshBatteryChart(samples: windowed),
                  ),
                  MeshChartSection(
                    title: l10n.meshtasticNodesHistory,
                    samples: samples,
                    builder: (windowed) => MeshNodesChart(samples: windowed),
                  ),
                  MeshChartSection(
                    title: l10n.meshtasticTrafficHistory,
                    samples: samples,
                    builder: (windowed) => MeshTrafficChart(samples: windowed),
                  ),
                  // The radio's own counters, one full-width chart each.
                  for (final ratio in MeshRatio.values)
                    MeshChartSection(
                      title: MeshRatioChart.titleOf(ratio, l10n),
                      samples: samples,
                      builder: (windowed) =>
                          MeshRatioChart(ratio: ratio, samples: windowed),
                    ),
                ],
              );
            },
          ),
          StreamBuilder<MeshTraffic>(
            initialData: service.traffic,
            stream: service.trafficStream,
            builder: (context, snapshot) => _InfoSection(
              title: l10n.meshtasticTraffic,
              rows: _traffic(l10n, snapshot.data ?? const MeshTraffic()),
            ),
          ),
          _InfoSection(
            title: l10n.meshtasticChannels,
            rows: [
              for (final channel in service.channels)
                if (channel.enabled)
                  (
                    // l10n-ignore: channel index label
                    'CH${channel.index}',
                    channel.name.isEmpty
                        // l10n-ignore: firmware's own name for an unnamed channel
                        ? '(default)'
                        : channel.name,
                  ),
            ],
          ),
        ],
      ],
    );
  }

  List<(String, String)> _device(
    AppLocalizations l10n,
    MeshRadioInfo radio,
  ) => [
    (l10n.meshtasticName, radio.longName ?? '—'),
    // l10n-ignore: node id in the hex form the mesh uses
    (l10n.meshtasticNodeId, '!${radio.nodeNum.toRadixString(16)}'),
    if (radio.shortName != null) (l10n.meshtasticShortName, radio.shortName!),
    (l10n.meshtasticHardware, radio.hardware ?? '—'),
    (l10n.meshtasticFirmware, radio.firmware ?? '—'),
    (l10n.meshtasticRole, radio.role ?? '—'),
  ];

  List<(String, String)> _power(AppLocalizations l10n, MeshRadioInfo radio) => [
    (
      l10n.meshtasticBattery,
      radio.isPluggedIn
          ? l10n.meshtasticExternalPower
          : radio.batteryPercent == null
          ? '—'
          // l10n-ignore: percentage readout
          : '${radio.batteryPercent}%',
    ),
    if (radio.voltage != null)
      // l10n-ignore: volts
      (l10n.meshtasticVoltage, '${radio.voltage!.toStringAsFixed(2)} V'),
    if (radio.uptime != null)
      (l10n.meshtasticUptime, meshDurationLabel(radio.uptime!)),
    // The age matters: the radio broadcasts telemetry every few minutes, so a
    // charge figure with no timestamp reads as live when it isn't.
    (l10n.meshtasticReadingAge, meshSinceLabel(radio.metricsAt)),
  ];

  List<(String, String)> _lora(
    AppLocalizations l10n,
    MeshRadioInfo radio,
    MeshLink link,
  ) => [
    (l10n.meshtasticRegionLabel, radio.region ?? '—'),
    (l10n.meshtasticPreset, radio.modemPreset ?? '—'),
    if (radio.hopLimit != null) (l10n.meshtasticHopLimit, '${radio.hopLimit}'),
    if (radio.txPower != null)
      // l10n-ignore: dBm
      (l10n.meshtasticTxPower, '${radio.txPower} dBm'),
    if (radio.channelUtilization != null)
      (
        l10n.meshtasticChannelUse,
        // l10n-ignore: percentage readout
        '${radio.channelUtilization!.toStringAsFixed(1)}%',
      ),
    if (radio.airUtilTx != null)
      // l10n-ignore: percentage readout
      (l10n.meshtasticAirtime, '${radio.airUtilTx!.toStringAsFixed(1)}%'),
    (
      l10n.meshtasticDpipChannel,
      link.dpipChannel == null
          ? '—'
          // l10n-ignore: channel index label
          : '${DpipMeshChannel.name} CH${link.dpipChannel}',
    ),
  ];

  List<(String, String)> _traffic(AppLocalizations l10n, MeshTraffic traffic) =>
      [
        (
          l10n.meshtasticReceived,
          // l10n-ignore: packet/byte counters
          '${traffic.rxPackets} · ${meshBytesLabel(traffic.rxBytes)}',
        ),
        (
          l10n.meshtasticSent,
          // l10n-ignore: packet/byte counters
          '${traffic.txPackets} · ${meshBytesLabel(traffic.txBytes)}',
        ),
        if (traffic.rxUndecoded > 0)
          (l10n.meshtasticUndecoded, '${traffic.rxUndecoded}'),
        (l10n.meshtasticLastReceived, meshSinceLabel(traffic.lastRx)),
        (l10n.meshtasticLastSent, meshSinceLabel(traffic.lastTx)),
        for (final entry in traffic.rxByPort.entries)
          (meshPortLabel(entry.key), '${entry.value}'),
      ];
}

/// A titled block of label/value rows.
class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  value,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
