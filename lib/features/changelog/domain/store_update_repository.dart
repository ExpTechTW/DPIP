import 'package:dpip/core/error/result.dart';

/// Store-owned availability, independent of the GitHub release timeline.
class StoreUpdate {
  const StoreUpdate({this.version, this.buildCode, this.releasedAt});

  final String? version;
  final int? buildCode;
  final DateTime? releasedAt;
}

abstract interface class StoreUpdateRepository {
  Future<Result<StoreUpdate?>> appStore({required String bundleId});
  Future<Result<StoreUpdate?>> playStore();
}
