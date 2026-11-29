import 'package:dpip/core/error/result.dart';

/// Store-owned availability, independent of the GitHub release timeline.
class StoreUpdate {
  const StoreUpdate({
    this.version,
    this.buildCode,
    this.releasedAt,
    this.minimumOsVersion,
  });

  final String? version;
  final int? buildCode;
  final DateTime? releasedAt;

  /// The oldest OS the store's build installs on (`15.0`), when the store
  /// says — Apple's lookup does. A phone below it would be sent to a listing
  /// with nothing to install.
  final String? minimumOsVersion;
}

abstract interface class StoreUpdateRepository {
  Future<Result<StoreUpdate?>> appStore({required String bundleId});
  Future<Result<StoreUpdate?>> playStore();
}
