/// What the platform last said about each grant on the permission checklist.
library;

import 'package:dpip/core/platform/background/background_execution.dart';
import 'package:dpip/core/platform/background/unused_app_restrictions.dart';

/// The things the checklist can ask for, one per trip to a system prompt or
/// screen.
enum PermissionItem {
  notify,
  critical,
  urgent,
  location,
  background,
  execution,
  battery,
  unusedApp,
  vendor,
  liveActivities,

  /// The trip to Settings to turn the live presentation off: nothing is
  /// demanded of it, so coming back with it still on is no failure.
  liveActivitiesOff,
}

/// One sweep over every grant but the urgent channels, which are read on their
/// own.
class PermissionReadings {
  const PermissionReadings({
    this.notify = false,
    this.critical = false,
    this.location = false,
    this.background = false,
    this.battery = false,
    this.unusedApp = UnusedAppRestrictions.unavailable,
    this.execution = const BackgroundExecutionStatus(),
  });

  final bool notify;
  final bool critical;
  final bool location;
  final bool background;
  final bool battery;

  /// Whether Android will hibernate the app and revoke its permissions.
  /// Starts at [UnusedAppRestrictions.unavailable] so the row stays hidden
  /// until the platform has actually answered — showing a warning for one
  /// frame on a device that turns out to be exempt is worse than showing it
  /// a frame late.
  final UnusedAppRestrictions unusedApp;

  /// Whether the OS will run background work at all, and what the vendor adds
  /// on top. Starts unknown for the same reason as above — every field defaults
  /// to the healthy answer, so nothing is accused before the platform speaks.
  final BackgroundExecutionStatus execution;

  /// The manufacturer as a person would write it. `Build.MANUFACTURER` is not
  /// display text — it arrives as `samsung`, `HUAWEI`, `Xiaomi` — and this
  /// string is read inside a sentence, so it is title-cased rather than shown
  /// raw. Multi-word names keep every word capitalised.
  String get vendorName {
    final raw = execution.manufacturer?.trim() ?? '';
    if (raw.isEmpty) return raw;
    return raw
        .split(RegExp(r'\s+'))
        .map(
          (word) => word.length <= 1
              ? word.toUpperCase()
              : word[0].toUpperCase() + word.substring(1).toLowerCase(),
        )
        .join(' ');
  }

  /// Whether these readings say [item] needs nothing more. [liveActivities] is
  /// passed in because it is read by `PermissionHealth`, not by the sweep.
  bool satisfies(
    PermissionItem? item, {
    required bool? liveActivities,
  }) => switch (item) {
    PermissionItem.notify => notify,
    PermissionItem.critical => critical,
    // The section is many channels behind one item, so a single verdict cannot
    // say anything useful about it. Its feedback is per channel instead, in
    // `urgentUnchangedHint`, and it never reaches here: the checklist's
    // `_recheck` routes the urgent item away from this sweep.
    PermissionItem.urgent => true,
    PermissionItem.location => location,
    PermissionItem.background => background,
    PermissionItem.execution => !execution.restricted,
    PermissionItem.battery => battery,
    PermissionItem.unusedApp => unusedApp == UnusedAppRestrictions.exempt,
    // Null is "does not apply", and a row that no longer applies has nothing
    // left to ask for.
    PermissionItem.liveActivities => liveActivities != false,
    PermissionItem.liveActivitiesOff => true,
    PermissionItem.vendor || null => false,
  };
}
