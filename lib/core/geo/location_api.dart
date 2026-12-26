import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/network/api_paths.dart';
import 'package:dpip/core/network/notify_request_lane.dart';
import 'package:dpip/core/network/region/api_region.dart';

/// Device-location endpoint on the region-aware [ApiClient].
///
/// Migrated from the legacy `api-1` host to `api.core-tnn1`
/// ([ApiTier.coreExclusiveApi]). One core region is the **primary** and the
/// other a hot standby, which answers `307` naming the primary rather than
/// serving the write itself. Which region is primary is the backend's call and
/// has moved: tyo1 redirected to tnn1 on 2026-11-20, and tnn1 to tyo1 on
/// 2026-11-28. That is why the tier stays exclusive instead of becoming
/// region-redundant: there is no second origin to fail over to, only a redirect
/// that names the one primary. Dio follows it (the default `followRedirects`),
/// and the redirect never reaches `validateStatus`, which accepts 2xx and 304
/// only.
///
/// The report goes through the [NotifyRequestLane]: the backend rate-limits it
/// per address together with the notify routes.
class LocationApi {
  const LocationApi(this._client, this._lane);

  final ApiClient _client;
  final NotifyRequestLane _lane;

  /// Reports the device's coordinates for push targeting; the backend resolves
  /// and returns the township. Triggered by **distance moved**, not by the
  /// Home region switch.
  ///
  /// `GET https://api.core-tnn1.exptech.dev/api/v2/location/{platform}/{token}/{version}/{lat},{lng}`
  /// — [platform] is `1` for iOS, `0` for Android.
  Future<dynamic> updateDeviceLocation({
    required int platform,
    required String token,
    required String version,
    required double lat,
    required double lng,
  }) => _lane.run(
    () => _client.get(
      ApiTier.coreExclusiveApi,
      '${ApiPaths.location}$platform/$token/$version/$lat,$lng',
    ),
  );
}
