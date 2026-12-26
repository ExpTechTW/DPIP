/// Lightweight earthquake-report row from `GET /api/v2/eq/report` (no area
/// `list` — that lives on the detail endpoint).
library;

import 'package:dpip/features/earthquake/domain/report/report_identity.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'partial_earthquake_report.freezed.dart';
part 'partial_earthquake_report.g.dart';

/// One entry in the paginated report list — epicentre, magnitude, max intensity,
/// and the CWA/ExpTech id used to fetch the full report.
@freezed
abstract class PartialEarthquakeReport
    with _$PartialEarthquakeReport, ReportIdentity {
  const PartialEarthquakeReport._();

  const factory PartialEarthquakeReport({
    required String id,
    @JsonKey(name: 'lon') required double longitude,
    @JsonKey(name: 'lat') required double latitude,
    @JsonKey(name: 'loc') required String location,
    required double depth,
    @JsonKey(name: 'mag') required double magnitude,
    @JsonKey(name: 'int') required int intensity,

    /// Origin time as Unix **milliseconds**.
    required int time,
    required int trem,
    required String md5,
  }) = _PartialEarthquakeReport;

  factory PartialEarthquakeReport.fromJson(Map<String, dynamic> json) =>
      _$PartialEarthquakeReportFromJson(json);
}
