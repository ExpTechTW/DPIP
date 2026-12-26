/// The radio panel's history charts — one visual language, four questions.
///
/// Every chart here is the same construction: a legend whose entries carry the
/// current reading (identity never rests on colour alone), an analysis line of
/// small stats where the data supports one, and a touch-enabled line chart on
/// a recessive grid with the day's bounds and midpoint on the time axis.
/// The shared scaffold ([MeshChart]) is what keeps them from drifting apart.
/// The battery chart, which also reads a trend, is `mesh_battery_chart.dart`.
///
/// Axis policy, per chart: utilization and battery live on axes whose meaning
/// is fixed (percent — battery pinned to 0–100 so a healthy pack's 2% sag is
/// not magnified into a cliff); counts and rates follow their data with
/// headroom. One axis per chart, always — a second scale gets its own chart
/// or a legend reading, never a second y-axis.
library;

import 'dart:math' as math;

import 'package:dpip/core/meshtastic/data/mesh_store.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_chart.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Channel/air utilization — how busy the mesh's airtime is.
class MeshUtilizationChart extends StatelessWidget {
  const MeshUtilizationChart({super.key, required this.samples});

  /// Oldest first, inside [MeshStore.metricRetention].
  final List<MeshMetricSample> samples;

  /// Series colours, stepped per mode from the same two hues and validated
  /// against each surface (lightness band, chroma, CVD separation at
  /// ΔE ≥ 8, and 3:1 contrast). Dark is its own step, not a flip.
  static const Color _channelLight = Color(0xFF1E88E5);
  static const Color _airLight = Color(0xFFD97706);
  static const Color _channelDark = Color(0xFF3D96E8);
  static const Color _airDark = Color(0xFFBF8517);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final channelColor = dark ? _channelDark : _channelLight;
    final airColor = dark ? _airDark : _airLight;

    // Two lists on purpose. `readings` is what exists, and answers the
    // legend, the stats and the axis bounds. `samples` is every slice of the
    // day — including the ones that carried nothing — and is what gets
    // plotted, so `meshChartLine` can break at the holes. Handing the filtered
    // list to the plotter is what re-bridges a gap: the missing slices simply
    // stop existing and the line runs straight across the time they occupied.
    final readings = [
      for (final sample in samples)
        if (sample.channelUtilization != null || sample.airUtilTx != null)
          sample,
    ];
    if (readings.length < 2) return const MeshChartEmpty();
    final points = samples;

    // The axis follows the data so a mesh idling under 10% is readable, with
    // a floor so a quiet radio isn't magnified into a dramatic one.
    final peak = readings.fold<double>(0, (max, sample) {
      final channel = sample.channelUtilization ?? 0;
      final air = sample.airUtilTx ?? 0;
      return [max, channel, air].reduce((a, b) => a > b ? a : b);
    });
    final channelValues = [
      for (final p in readings)
        if (p.channelUtilization != null) p.channelUtilization!,
    ];
    final avg = channelValues.isEmpty
        ? null
        : channelValues.reduce((a, b) => a + b) / channelValues.length;

    return MeshChart(
      legend: [
        MeshChartLegendEntry(
          color: channelColor,
          label: l10n.meshtasticChannelUse,
          // l10n-ignore: percentage readout
          text: _pct(readings.last.channelUtilization),
        ),
        MeshChartLegendEntry(
          color: airColor,
          label: l10n.meshtasticAirtime,
          // l10n-ignore: percentage readout
          text: _pct(readings.last.airUtilTx),
        ),
      ],
      stats: [
        if (avg != null)
          // l10n-ignore: percentage readout
          (l10n.meshtasticStatAvg, '${avg.toStringAsFixed(1)}%'),
        // l10n-ignore: percentage readout
        (l10n.meshtasticStatPeak, '${peak.toStringAsFixed(1)}%'),
      ],
      minY: 0,
      maxY: peak <= 10 ? 10.0 : (peak * 1.2).ceilToDouble(),
      // l10n-ignore: percentage axis tick
      leftLabel: (value) => '${value.round()}%',
      first: points.first.at,
      last: points.last.at,
      series: [
        // Air time first so the channel line draws over its fill.
        ...meshChartLine(points, (s) => s.airUtilTx, airColor, filled: true),
        ...meshChartLine(points, (s) => s.channelUtilization, channelColor),
      ],
      tooltipUnit: '%',
    );
  }

  static String _pct(double? value) =>
      value == null ? '—' : '${value.toStringAsFixed(1)}%';
}

/// How many nodes the radio could see through the day, and how many of them
/// were recently heard — the mesh's coverage health.
class MeshNodesChart extends StatelessWidget {
  const MeshNodesChart({super.key, required this.samples});

  final List<MeshMetricSample> samples;

  /// Same validated palette family as the utilization pair — counts get the
  /// violet/teal steps so the four charts never reuse a hue for a different
  /// meaning.
  static const Color _totalLight = Color(0xFF7B1FA2);
  static const Color _totalDark = Color(0xFFAB63C6);
  static const Color _onlineLight = Color(0xFF00796B);
  static const Color _onlineDark = Color(0xFF2FA595);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final totalColor = dark ? _totalDark : _totalLight;
    final onlineColor = dark ? _onlineDark : _onlineLight;

    // See [MeshUtilizationChart]: readings answer the legend, every sample
    // gets plotted so the line can break where the radio said nothing.
    final readings = [
      for (final sample in samples)
        if (sample.nodesTotal != null) sample,
    ];
    if (readings.length < 2) return const MeshChartEmpty();
    final points = samples;

    final peakOnline = readings.fold<int>(
      0,
      (max, s) => math.max(max, s.nodesOnline ?? 0),
    );
    final ceiling = readings.fold<int>(
      1,
      (max, s) => math.max(max, s.nodesTotal ?? 0),
    );

    return MeshChart(
      legend: [
        MeshChartLegendEntry(
          color: totalColor,
          label: l10n.meshtasticNodesTotal,
          text: '${readings.last.nodesTotal}',
        ),
        MeshChartLegendEntry(
          color: onlineColor,
          label: l10n.meshtasticNodesOnline,
          text: '${readings.last.nodesOnline ?? '—'}',
        ),
      ],
      stats: [(l10n.meshtasticStatPeak, '$peakOnline')],
      minY: 0,
      maxY: (ceiling * 1.15).ceilToDouble(),
      leftLabel: (value) => '${value.round()}',
      first: points.first.at,
      last: points.last.at,
      series: [
        ...meshChartLine(points, (s) => s.nodesTotal?.toDouble(), totalColor),
        ...meshChartLine(
          points,
          (s) => s.nodesOnline?.toDouble(),
          onlineColor,
          filled: true,
        ),
      ],
      tooltipUnit: '',
    );
  }
}

/// Packets in and out per sample slice — the day's activity rhythm.
class MeshTrafficChart extends StatelessWidget {
  const MeshTrafficChart({super.key, required this.samples});

  final List<MeshMetricSample> samples;

  static const Color _rxLight = Color(0xFF0288D1);
  static const Color _rxDark = Color(0xFF3FA1DC);
  static const Color _txLight = Color(0xFFC2185B);
  static const Color _txDark = Color(0xFFD35186);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rxColor = dark ? _rxDark : _rxLight;
    final txColor = dark ? _txDark : _txLight;

    // See [MeshUtilizationChart]: readings answer the legend, every sample
    // gets plotted so the line can break where nothing was counted.
    final readings = [
      for (final sample in samples)
        if (sample.rxPackets != null || sample.txPackets != null) sample,
    ];
    if (readings.length < 2) return const MeshChartEmpty();
    final points = samples;

    var rxTotal = 0, txTotal = 0, peak = 0;
    for (final p in readings) {
      rxTotal += p.rxPackets ?? 0;
      txTotal += p.txPackets ?? 0;
      peak = math.max(peak, math.max(p.rxPackets ?? 0, p.txPackets ?? 0));
    }

    return MeshChart(
      legend: [
        MeshChartLegendEntry(
          color: rxColor,
          label: l10n.meshtasticRx,
          text: '$rxTotal',
        ),
        MeshChartLegendEntry(
          color: txColor,
          label: l10n.meshtasticTx,
          text: '$txTotal',
        ),
      ],
      stats: [(l10n.meshtasticStatPeak, '$peak')],
      minY: 0,
      maxY: math.max(4, peak * 1.2).ceilToDouble(),
      leftLabel: (value) => '${value.round()}',
      first: points.first.at,
      last: points.last.at,
      series: [
        ...meshChartLine(
          points,
          (s) => s.rxPackets?.toDouble(),
          rxColor,
          filled: true,
        ),
        ...meshChartLine(points, (s) => s.txPackets?.toDouble(), txColor),
      ],
      tooltipUnit: '',
    );
  }
}
