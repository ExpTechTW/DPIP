/// Decides whether a store has an update to offer — and when it has none, why.
///
/// Pure, like `update_check.dart`: the store's answer, the running build, the
/// device and what was already offered go in, one decision comes out, so every
/// reason to stay quiet is tested without a store.
library;

import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/features/changelog/domain/app_version.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';

/// Why the store check offered nothing. Named in the update-check log line, so
/// a prompt that never came can be explained from the log alone.
enum StoreUpdateHold {
  /// The store had nothing for this install, or could not be asked.
  none,

  /// The store's build is not newer than the one running.
  current,

  /// The App Store release is less than an hour old, or gives no time.
  gate,

  /// The store's build needs a newer OS than this device runs.
  minOs,

  /// This build was already offered once.
  prompted,

  /// A store prompt was shown less than [storePromptInterval] ago.
  tooSoon,

  /// The store was asked less than [storeCheckInterval] ago.
  checked,
}

/// The least time between two store prompts, whatever they offer.
///
/// Play's internal track receives a snapshot on every push to main, so for an
/// internal tester "once per build" is nearly once a day. A user on a release
/// track sees one release a cycle and never meets this.
const Duration storePromptInterval = Duration(days: 3);

/// The least time between two questions to the store.
///
/// Apple's lookup is ~17.6 KB with no ETag to revalidate against, and a cold
/// start is not a reason to spend that again on a phone on a metered plan.
const Duration storeCheckInterval = Duration(hours: 6);

/// Whether the store may be asked now: null when it may, else what holds it.
///
/// [promptedAt] and [checkedAt] are this device's own stamps, aged by the same
/// clock that wrote them. One from the future — the clock was set back since —
/// holds nothing, or a clock wound back a year would silence the prompt for a
/// year.
StoreUpdateHold? storeCheckHold({
  required DateTime now,
  DateTime? checkedAt,
  DateTime? promptedAt,
}) {
  bool within(DateTime? stamp, Duration window) {
    if (stamp == null) return false;
    final age = now.difference(stamp);
    return !age.isNegative && age < window;
  }

  if (within(promptedAt, storePromptInterval)) return StoreUpdateHold.tooSoon;
  if (within(checkedAt, storeCheckInterval)) return StoreUpdateHold.checked;
  return null;
}

/// The store check's outcome: an [offer], or the [hold] that kept it back.
final class StoreUpdateDecision {
  const StoreUpdateDecision.offer(StoreUpdate this.offer) : hold = null;
  const StoreUpdateDecision.hold(StoreUpdateHold this.hold) : offer = null;

  final StoreUpdate? offer;
  final StoreUpdateHold? hold;
}

/// The update to offer, or null — [decideStoreUpdate] without the reason.
StoreUpdate? findStoreUpdate({
  required StoreUpdate? update,
  required InstallSource source,
  required String currentVersion,
  required int currentBuild,
  required DateTime now,
  String? osVersion,
  String? promptedVersion,
  int promptedBuild = 0,
}) => decideStoreUpdate(
  update: update,
  source: source,
  currentVersion: currentVersion,
  currentBuild: currentBuild,
  now: now,
  osVersion: osVersion,
  promptedVersion: promptedVersion,
  promptedBuild: promptedBuild,
).offer;

/// Whether [update] — the store's answer for this install — is worth a prompt.
///
/// Play is judged by its version code alone: it names no version and no
/// release time, and the code is what both stores order by. The App Store is
/// judged by its version, an hour after release, on an iOS that can install
/// it. Either way, once per build.
StoreUpdateDecision decideStoreUpdate({
  required StoreUpdate? update,
  required InstallSource source,
  required String currentVersion,
  required int currentBuild,
  required DateTime now,
  String? osVersion,
  String? promptedVersion,
  int promptedBuild = 0,
}) {
  const none = StoreUpdateDecision.hold(StoreUpdateHold.none);
  if (update == null) return none;
  if (source == InstallSource.playStore) {
    final code = update.buildCode;
    if (code == null || code <= 0) return none;
    if (code <= currentBuild) {
      return const StoreUpdateDecision.hold(StoreUpdateHold.current);
    }
    if (code <= promptedBuild) {
      return const StoreUpdateDecision.hold(StoreUpdateHold.prompted);
    }
    return StoreUpdateDecision.offer(update);
  }
  if (source != InstallSource.appStore) return none;
  final version = _storeVersion(update.version);
  final current = _storeVersion(currentVersion);
  if (version == null || current == null) return none;
  if (!(version > current)) {
    return const StoreUpdateDecision.hold(StoreUpdateHold.current);
  }
  final releasedAt = update.releasedAt;
  if (releasedAt == null ||
      now.difference(releasedAt) < const Duration(hours: 1)) {
    return const StoreUpdateDecision.hold(StoreUpdateHold.gate);
  }
  // A build this iPhone cannot install is not an update for it: the App Store
  // would open on a listing with nothing to tap. Held back only when both
  // sides are known — a device that cannot name its OS is not kept from
  // updates on a guess.
  final minimumOs = _storeVersion(update.minimumOsVersion);
  final os = _storeVersion(osVersion);
  if (minimumOs != null && os != null && os < minimumOs) {
    return const StoreUpdateDecision.hold(StoreUpdateHold.minOs);
  }
  // The store's own prompted key, never the GitHub one: a GitHub prompt for
  // the same release came before the store had it (see
  // `SettingKeys.storeUpdatePromptedVersion`).
  final prompted = _storeVersion(promptedVersion);
  if (prompted != null && !(version > prompted)) {
    return const StoreUpdateDecision.hold(StoreUpdateHold.prompted);
  }
  return StoreUpdateDecision.offer(update);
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
