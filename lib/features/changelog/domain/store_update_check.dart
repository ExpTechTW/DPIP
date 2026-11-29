import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/features/changelog/domain/app_version.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';

StoreUpdate? findStoreUpdate({
  required StoreUpdate? update,
  required InstallSource source,
  required String currentVersion,
  required int currentBuild,
  required DateTime now,
  String? osVersion,
  String? promptedVersion,
  int promptedBuild = 0,
}) {
  if (update == null) return null;
  if (source == InstallSource.playStore) {
    final code = update.buildCode;
    return code != null &&
            code > 0 &&
            code > currentBuild &&
            code > promptedBuild
        ? update
        : null;
  }
  if (source != InstallSource.appStore) return null;
  final releasedAt = update.releasedAt;
  if (releasedAt == null ||
      now.difference(releasedAt) < const Duration(hours: 1)) {
    return null;
  }
  final version = _storeVersion(update.version);
  final current = _storeVersion(currentVersion);
  if (version == null || current == null || !(version > current)) return null;
  // A build this iPhone cannot install is not an update for it: the App Store
  // would open on a listing with nothing to tap. Held back only when both
  // sides are known — a device that cannot name its OS is not kept from
  // updates on a guess.
  final minimumOs = _storeVersion(update.minimumOsVersion);
  final os = _storeVersion(osVersion);
  if (minimumOs != null && os != null && os < minimumOs) return null;
  // The store's own prompted key, never the GitHub one: a GitHub prompt for
  // the same release came before the store had it (see
  // `SettingKeys.storeUpdatePromptedVersion`).
  final prompted = _storeVersion(promptedVersion);
  if (prompted != null && !(version > prompted)) return null;
  return update;
}

/// [version] the way the app writes it: without the trailing zero components
/// App Store Connect adds.
///
/// The train `26.4` is listed by Apple as `26.4.0`, while the app, its tags
/// and its changelog all say `26.4` — so the prompt would name a version
/// nothing else does. At least two components stay (`27.0`), and anything
/// that is not a plain dotted number is left alone for the caller to reject.
String trimStoreVersion(String version) {
  if (!_numeric.hasMatch(version)) return version;
  final parts = version.split('.');
  while (parts.length > 2 && _zero.hasMatch(parts.last)) {
    parts.removeLast();
  }
  return parts.join('.');
}

final RegExp _numeric = RegExp(r'^\d+(?:\.\d+)*$');
final RegExp _zero = RegExp(r'^0+$');

AppVersion? _storeVersion(String? value) {
  if (value == null) return null;
  // Store versions are numeric; never interpret a snapshot label as a train.
  if (!_numeric.hasMatch(value)) return null;
  return AppVersion.tryParse(value);
}
