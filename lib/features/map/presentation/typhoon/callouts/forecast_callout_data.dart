/// What a typhoon forecast card says: CWA's bulletin wording for one predicted
/// fix.
///
/// l10n-ignore-file: CWA bulletin tips are fixed Traditional Chinese on the map
library;

import 'package:dpip/features/typhoon/domain/compass_direction.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:flutter/foundation.dart';

/// Structured rows for a full forecast tip (also used by tests).
@immutable
class ForecastCalloutData {
  const ForecastCalloutData({
    required this.title,
    required this.rows,
    this.note,
  });

  factory ForecastCalloutData.from(TrackForecast f) {
    final rows = <({String label, String value})>[];
    if (f.pressure != null) {
      rows.add((label: '中心氣壓', value: '${f.pressure!.toStringAsFixed(0)} 百帕'));
    }
    if (f.wind != null) {
      rows.add((label: '最大風速', value: '每秒 ${f.wind!.toStringAsFixed(0)} 公尺'));
    }
    if (f.gust != null) {
      rows.add((label: '瞬間陣風', value: '每秒 ${f.gust!.toStringAsFixed(0)} 公尺'));
    }
    if (f.speed != null) {
      rows.add((label: '移動時速', value: '${f.speed!.toStringAsFixed(0)} 公里／時'));
    }
    final dir = compassDirection(f.direction);
    if (dir != null) {
      rows.add((label: '移動方向', value: dir.zh));
    } else if (f.direction != null && f.direction!.isNotEmpty) {
      rows.add((label: '移動方向', value: f.direction!));
    }
    if (f.r15 != null) {
      rows.add((label: '七級風半徑', value: '${f.r15!.toStringAsFixed(0)} 公里'));
    }
    String? note;
    final state = f.state;
    if (state != null && state.isNotEmpty && state.first.trim().isNotEmpty) {
      note = state.first.trim();
    }
    return ForecastCalloutData(
      title: '預測 +${f.tau} 小時',
      rows: rows,
      note: note,
    );
  }

  final String title;
  final List<({String label, String value})> rows;
  final String? note;

  /// Layout estimate for collision (header + rows + optional note + pad).
  double get estimatedHeight {
    var h = 34.0; // header
    h += rows.length * 18.0;
    if (note != null) h += 28.0;
    h += 14.0; // padding
    return h;
  }
}

/// Legacy alias kept for the unit test import path.
String compactForecastCalloutText(TrackForecast forecast) {
  final d = ForecastCalloutData.from(forecast);
  final buf = StringBuffer(d.title);
  for (final r in d.rows) {
    buf.write('\n${r.label} ${r.value}');
  }
  if (d.note != null) buf.write('\n${d.note}');
  return buf.toString();
}
