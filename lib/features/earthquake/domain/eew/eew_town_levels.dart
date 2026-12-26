/// Each township's estimated shaking level for an EEW — the wash the
/// 強震監視器 paints over the island while an alert is up.
///
/// From the ML v1 intensity model when it is on this device (the level
/// TREM-Lite and the server give the same township for the same quake), and
/// from the attenuation formula ([EewEstimator.areaPga]) until then: the model
/// is fetched the first time the monitor opens, and an alert that arrives
/// before it has must still colour the map.
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_estimator.dart';
import 'package:dpip/shared/seismic/intensity.dart';

/// The ML v1 model, loaded on demand.
abstract interface class MlIntensityEstimator {
  /// Whether [townLevels] answers from the model.
  bool get ready;

  /// Makes the model ready: loads the copy kept on this device, downloading it
  /// first if there is none. Safe to call again and again — a load already
  /// under way is joined, and a failed download is not retried for a minute.
  /// Resolves to [ready].
  Future<bool> prepare();

  /// Each township's level (0–9) by code, or null while the model is not
  /// ready (or could not score this quake).
  Future<Map<String, int>?> townLevels(EewInfo info);
}

/// [info]'s township levels — the model's, or the formula's over [centroids]
/// while the model is unavailable. [fromModel] says which.
Future<({Map<String, int> levels, bool fromModel})> eewTownLevels(
  EewInfo info, {
  required MlIntensityEstimator? model,
  required Map<String, LatLng> centroids,
}) async {
  final levels = await model?.townLevels(info);
  if (levels != null) return (levels: levels, fromModel: true);
  final estimate = EewEstimator.areaPga(
    epicenter: info.latlng,
    depth: info.depth,
    mag: info.magnitude,
    regionCentroids: centroids,
  );
  return (
    levels: {
      for (final entry in estimate.regions.entries)
        entry.key: Intensity.toScale(entry.value.i),
    },
    fromModel: false,
  );
}

/// The highest level in [levels] that the wash actually paints, or null when
/// it paints none (every township at 0 is transparent).
///
/// This is what the legend's ceiling has to follow, not the warning's reported
/// `max`: [eewTownLevels] scores townships itself — the ML model, or the
/// formula until it loads — and can put one higher than the round number the
/// alert reports. A colour painted on the map with no row beside it is read as
/// some other intensity, which is the one thing a legend may not do.
int? highestPaintedLevel(Map<String, int> levels) {
  int? highest;
  for (final level in levels.values) {
    if (level <= 0) continue;
    if (highest == null || level > highest) highest = level;
  }
  return highest;
}

/// Includes both the warning's maximum and every level painted on the map.
/// Returns null only when neither maximum is known.
int? legendCeiling({int? reportedMax, int? paintedMax}) {
  if (reportedMax == null) return paintedMax;
  if (paintedMax == null || reportedMax >= paintedMax) return reportedMax;
  return paintedMax;
}

/// The highest maximum the uncancelled [alerts] report (0–9), or null when
/// there are none — the [legendCeiling]'s `reportedMax`.
int? highestReportedLevel(List<Eew> alerts) {
  int? highest;
  for (final alert in alerts) {
    if (alert.isCancelled) continue;
    final level = alert.info.max.clamp(0, 9);
    if (highest == null || level > highest) highest = level;
  }
  return highest;
}

/// The alert whose shaking the wash tints: the one the card at [index] shows,
/// or null when there is none — or when that one is cancelled, since there is
/// no shaking to tint.
Eew? eewForWash(List<Eew> alerts, int index) {
  if (alerts.isEmpty) return null;
  final shown = alerts[index % alerts.length];
  return shown.isCancelled ? null : shown;
}

/// What the wash for [selected] depends on, or null for no wash: the wash is
/// painted again only when this changes. The model becoming ready mid-alert
/// repaints the same serial from its levels.
String? eewWashKey(Eew? selected, {required bool modelReady}) =>
    selected == null ? null : '${selected.id}:${selected.serial}:$modelReady';
