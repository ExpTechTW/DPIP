/// The battery chart of the radio panel, and the trend read off it.
library;

import 'package:dpip/core/meshtastic/data/mesh_store.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_chart.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/models/series_runs.dart';
import 'package:material_ui/material_ui.dart';

/// The radio's battery over the day, with drain analysis.
class MeshBatteryChart extends StatelessWidget {
  const MeshBatteryChart({super.key, required this.samples});

  final List<MeshMetricSample> samples;

  static const Color _light = Color(0xFF2E7D32);
  static const Color _dark = Color(0xFF67BB6E);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = theme.brightness == Brightness.dark ? _dark : _light;

    // Enough battery readings to draw a line.
    final batteryPoints = [
      for (final sample in samples)
        if (sample.batteryPercent != null) sample,
    ];
    if (batteryPoints.length < 2) return const MeshChartEmpty();

    // The chart plots **every** sample, gapped or not: a sample without a
    // battery reading sits on the time axis as a hole, and `meshChartLine`
    // breaks there. Filtering first — as the old code did — handed it a
    // gapless series and re-bridged the gap it was supposed to show.
    final points = samples;
    final current = batteryPoints.last.batteryPercent!;
    final voltage = batteryPoints.last.voltage;
    final drain = _drainPerHour(batteryPoints);

    return MeshChart(
      legend: [
        MeshChartLegendEntry(
          color: color,
          label: l10n.meshtasticBattery,
          // l10n-ignore: percentage readout
          text: '${current.clamp(0, 100)}%',
        ),
        if (voltage != null)
          MeshChartLegendEntry(
            color: theme.colorScheme.outline,
            label: l10n.meshtasticVoltage,
            // l10n-ignore: volts readout
            text: '${voltage.toStringAsFixed(2)} V',
          ),
      ],
      stats: [
        if (drain != null && drain < -0.05) ...[
          // l10n-ignore: rate readout
          (l10n.meshtasticStatDrain, '${drain.toStringAsFixed(1)}%/h'),
          if (current <= 100)
            (l10n.meshtasticStatEta, _etaLabel(l10n, current, -drain)),
        ] else if (drain != null && drain > 0.05) ...[
          (l10n.meshtasticStatTrend, l10n.meshtasticStatCharging),
          // l10n-ignore: rate readout
          (l10n.meshtasticStatDrain, '+${drain.toStringAsFixed(1)}%/h'),
          // How long to full, by the same fit — the question a charging pack
          // raises is when it will be ready, and it is the same arithmetic
          // with the distance measured upwards.
          if (current < 100)
            (l10n.meshtasticStatFull, _etaLabel(l10n, 100 - current, drain)),
        ] else if (drain != null)
          (l10n.meshtasticStatTrend, l10n.meshtasticStatStable),
      ],
      minY: 0,
      maxY: 100,
      // l10n-ignore: percentage axis tick
      leftLabel: (value) => '${value.round()}%',
      first: points.first.at,
      last: points.last.at,
      series: [
        ...meshChartLine(
          points,
          // 101 means external power; the line stays a battery line, capped
          // at full.
          (s) => s.batteryPercent?.clamp(0, 100).toDouble(),
          color,
          filled: true,
        ),
      ],
      tooltipUnit: '%',
    );
  }

  /// How many readings the slope is fitted over.
  ///
  /// The *recent* trend, not the day's average. A pack that drained hard this
  /// morning and has been flat since would otherwise keep predicting a death
  /// that stopped approaching hours ago — and the estimate a user acts on is
  /// about what the radio is doing now. Sixty readings is roughly the last
  /// hour at the radio's usual cadence, long enough to average out the
  /// quantisation and short enough to follow a change.
  static const int _slopeWindow = 60;

  /// …and never across a hole, whatever the count says.
  ///
  /// The count alone is not a window. After an outage there may be only a
  /// handful of recent readings, and "the last sixty" then reaches back across
  /// the hole to whatever preceded it — fitting one line through an hour of
  /// now and an hour of yesterday, whose slope describes neither. So the fit
  /// is confined to the **trailing continuous run**, by the same rule the
  /// lines are drawn with ([splitSeriesRuns]).
  ///
  /// That rule is used rather than a fixed one-hour cutoff because it adapts
  /// to the feed: at the radio's usual one-a-minute cadence sixty readings
  /// *are* the last hour, and on a radio that reports hourly a fixed hour
  /// would leave one reading and refuse to answer at all — throwing away a
  /// perfectly good twelve-hour trend.

  /// Battery slope in %/hour from a least-squares fit over the most recent
  /// [_slopeWindow] on-battery samples (external-power readings pin at 101 and
  /// would fake a charge).
  ///
  /// A fit, not first-minus-last: telemetry percent is quantised and noisy,
  /// and two arbitrary endpoints turn one noisy reading into the whole
  /// answer. Null with under an hour of readings — a slope from minutes is
  /// noise.
  static double? _drainPerHour(List<MeshMetricSample> points) {
    final onBattery = [
      for (final p in points)
        if (p.batteryPercent != null && p.batteryPercent! <= 100) p,
    ];
    if (onBattery.isEmpty) return null;
    final runs = splitSeriesRuns<int>([
      for (final p in onBattery) (p.at, p.batteryPercent),
    ]);
    if (runs.isEmpty) return null;
    final recent = runs.last;
    final usable = recent.length <= _slopeWindow
        ? recent
        : recent.sublist(recent.length - _slopeWindow);
    if (usable.length < 3) return null;
    // Enough elapsed time for the fit to mean something. Deliberately shorter
    // than the hour [_slopeWindow] usually covers: sixty readings a minute
    // apart span fifty-nine, and an hour-long guard would reject exactly the
    // window this is fitted over.
    final spanMs =
        usable.last.$1.millisecondsSinceEpoch -
        usable.first.$1.millisecondsSinceEpoch;
    if (spanMs < 20 * 60 * 1000) return null;
    final n = usable.length;
    final t0 = usable.first.$1.millisecondsSinceEpoch;
    var sumX = 0.0, sumY = 0.0, sumXY = 0.0, sumX2 = 0.0;
    for (final (at, battery) in usable) {
      final x = (at.millisecondsSinceEpoch - t0) / (3600 * 1000);
      final y = battery!.toDouble();
      sumX += x;
      sumY += y;
      sumXY += x * y;
      sumX2 += x * x;
    }
    final denom = n * sumX2 - sumX * sumX;
    if (denom.abs() < 1e-9) return null;
    return (n * sumXY - sumX * sumY) / denom;
  }

  /// [distance] is how many percentage points remain to travel and [rate] how
  /// many per hour it is travelling — both positive, whichever way it is
  /// going.
  static String _etaLabel(AppLocalizations l10n, int distance, double rate) {
    final hours = distance / rate;
    if (hours >= 48) return l10n.meshtasticEtaDays((hours / 24).round());
    if (hours >= 1) return l10n.meshtasticEtaHours(hours.round());
    return l10n.meshtasticEtaHours(1);
  }
}
