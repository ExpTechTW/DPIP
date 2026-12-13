/// Tracks which release-highlights cycle the user has already walked through.
library;

import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:flutter/foundation.dart';

/// Persists the last release-highlights version shown before Home so returning
/// users updating to a new release cycle see the full-page highlights once,
/// while fresh installs completing onboarding go straight to Home.
///
/// Re-watching at any time stays available under More → Version Notes
/// (`AppRoutes.releaseHighlights`).
class ReleaseHighlightsStore extends ChangeNotifier {
  ReleaseHighlightsStore(this._settings);

  /// The release cycle compiled into this build's highlights package.
  ///
  /// Keep in lock-step with `ReleaseHighlightRepository`'s imported cycle
  /// (`dpip_release_highlights/27.1`). Bumping both together shows the new
  /// cycle's full-page highlights once after users update.
  static const String currentVersion = '27.1';

  final SettingsStore _settings;

  /// The last version the user finished (or skipped via fresh onboarding), or
  /// null if none has been recorded on this device.
  String? get seenVersion =>
      _settings.getString(SettingKeys.seenReleaseHighlights);

  /// Whether [currentVersion]'s highlights have already been completed.
  bool get isSeen => seenVersion == currentVersion;

  /// Marks [currentVersion] as seen (idempotent).
  Future<void> markSeen() async {
    if (isSeen) return;
    await _settings.setString(
      SettingKeys.seenReleaseHighlights,
      currentVersion,
    );
    notifyListeners();
  }

  /// Re-announces state after background durable-database recovery adopts rows
  /// written in a prior session (mirrors [OnboardingStore.reload]).
  void reload() => notifyListeners();
}
