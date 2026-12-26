import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/network/api_exception.dart';
import 'package:dpip/features/earthquake/data/earthquake_api.dart';
import 'package:dpip/features/earthquake/data/eew/eew_decoder.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_repository.dart';

/// [EewRepository] backed by the region-aware [EarthquakeApi].
///
/// Owns the JSON→model mapping and converts transport/decode errors into typed
/// [Failure]s via [guardResult], so nothing above the data layer touches raw
/// JSON or `dio`.
class EewRepositoryImpl implements EewRepository {
  /// [cwaOnly] is read fresh on every [activeEews] call (a closure, not a
  /// captured bool) so toggling `EewCwaOnlySettings` takes effect immediately.
  const EewRepositoryImpl(this._api, {required this.cwaOnly});

  final EarthquakeApi _api;
  final bool Function() cwaOnly;

  @override
  Future<Result<List<Eew>>> activeEews() => guardResult(
    () async => decodeEewAlerts(await _api.getEewRealtime(), cwaOnly: cwaOnly),
  );
}
