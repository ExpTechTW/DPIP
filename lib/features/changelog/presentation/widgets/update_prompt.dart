/// Checks once after startup. Store installs use store availability, while
/// sideloads use GitHub. TestFlight owns its own update notifications.
library;

import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/platform/device/device_info.dart';
import 'package:dpip/core/platform/install_source.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/setting_keys.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/core/version/app_build.dart';
import 'package:dpip/features/changelog/domain/changelog_repository.dart';
import 'package:dpip/features/changelog/domain/store_update_check.dart';
import 'package:dpip/features/changelog/domain/store_update_repository.dart';
import 'package:dpip/features/changelog/domain/update_check.dart';
import 'package:dpip/features/changelog/domain/update_destination.dart';
import 'package:dpip/features/changelog/presentation/widgets/update_sheet.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdatePrompt extends StatefulWidget {
  const UpdatePrompt({super.key});

  @override
  State<UpdatePrompt> createState() => _UpdatePromptState();
}

class _UpdatePromptState extends State<UpdatePrompt> {
  @override
  void initState() {
    super.initState();
    // After the first frame: a launch must not wait on GitHub, and a dialog
    // needs a Navigator that is already mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    // Read the providers before any await — the element may be gone after.
    final settings = context.read<SettingsStore>();
    final repository = context.read<ChangelogRepository>();
    final storeRepository = context.read<StoreUpdateRepository>();
    try {
      final info = await PackageInfo.fromPlatform();
      final source = await InstallSourceService.load();
      if (source == InstallSource.testFlight) return;
      if (source == InstallSource.appStore ||
          source == InstallSource.playStore) {
        // wall-clock: both stamps are written and aged by this one clock and
        // never compared with a time the store or a server gave.
        final now = DateTime.now();
        DateTime? stamp(SettingKey<int> key) => switch (settings.getInt(key)) {
          final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
          null => null,
        };
        final hold = storeCheckHold(
          now: now,
          checkedAt: stamp(SettingKeys.storeUpdateCheckedAtMs),
          promptedAt: stamp(SettingKeys.storeUpdatePromptedAtMs),
        );
        if (hold != null) {
          _logStore(source, null, hold);
          return;
        }
        await settings.setInt(
          SettingKeys.storeUpdateCheckedAtMs,
          now.millisecondsSinceEpoch,
        );
        final result = source == InstallSource.appStore
            ? await storeRepository.appStore(bundleId: info.packageName)
            : await storeRepository.playStore();
        if (result.failureOrNull case final failure?) {
          // Silence, as on the GitHub path: the store's own failure was
          // already reported where it happened.
          Log.debug('update check: $failure');
        }
        final answer = result.valueOrNull;
        final decision = decideStoreUpdate(
          update: answer,
          source: source,
          currentVersion: info.version,
          currentBuild: AppBuild.code,
          now: AppTime.utc,
          // Asked only when the store names a minimum to compare against.
          osVersion: answer?.minimumOsVersion == null
              ? null
              : await _osVersion(),
          // The store's own keys: the GitHub ones were written for releases
          // the store had not served yet, and must not hide its first offer.
          promptedVersion: settings.getString(
            SettingKeys.storeUpdatePromptedVersion,
          ),
          promptedBuild:
              settings.getInt(SettingKeys.storeUpdatePromptedBuild) ?? 0,
        );
        final update = decision.offer;
        _logStore(source, update, decision.hold);
        if (update == null || !mounted) return;
        if (update.version case final version?) {
          await settings.setString(
            SettingKeys.storeUpdatePromptedVersion,
            version,
          );
        }
        if (update.buildCode case final code?) {
          await settings.setInt(SettingKeys.storeUpdatePromptedBuild, code);
        }
        await settings.setInt(
          SettingKeys.storeUpdatePromptedAtMs,
          now.millisecondsSinceEpoch,
        );
        if (!mounted) return;
        await _show(source, version: update.version);
        return;
      }
      final result = await repository.releases();
      final releases = result.valueOrNull;
      if (releases == null) {
        // A failed check is silence, not an error banner: the app works fine
        // on the version it has, and there is nothing the user could do.
        Log.debug('update check: ${result.failureOrNull}');
        return;
      }
      final update = findUpdate(
        releases: releases,
        currentVersion: info.version,
        currentBuild: AppBuild.code,
        promptedVersion: settings.getString(SettingKeys.updatePromptedVersion),
        promptedBuild: settings.getInt(SettingKeys.updatePromptedBuild) ?? 0,
        installSource: source,
      );
      Log.info(
        'update check: current=${AppBuild.label} build=${AppBuild.code} '
        'source=${source.name} offer=${update?.tagName ?? 'none'}',
      );
      if (update == null || !mounted) return;

      // Recorded *before* showing, so this version is offered exactly once —
      // whichever button ends the dialog, and even if the process is killed
      // while it is on screen. A user who wants it again has the changelog.
      await settings.setString(
        SettingKeys.updatePromptedVersion,
        update.tagName,
      );
      final code = buildCodeOf(update);
      if (code != null) {
        await settings.setInt(SettingKeys.updatePromptedBuild, code);
      }
      if (!mounted) return;
      await _show(source, version: update.tagName, releaseUrl: update.htmlUrl);
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'update check');
    }
  }

  /// The store branch's decision line, the twin of the GitHub branch's: what
  /// runs, from where, what was offered — a version, or a Play version code —
  /// and, when nothing was, why.
  static void _logStore(
    InstallSource source,
    StoreUpdate? offer,
    StoreUpdateHold? hold,
  ) => Log.info(
    'update check: current=${AppBuild.label} build=${AppBuild.code} '
    'source=${source.name} '
    'offer=${offer == null ? 'none' : offer.version ?? '#${offer.buildCode}'}'
    '${hold == null ? '' : ' held=${hold.name}'}',
  );

  /// This device's OS version (`18.1`), or null when the platform will not
  /// say — which only means a store minimum cannot be checked.
  static Future<String?> _osVersion() async {
    try {
      final version = (await DeviceInfoService.load()).osVersion;
      return version.isEmpty ? null : version;
    } catch (error) {
      Log.debug('update check: no OS version ($error)');
      return null;
    }
  }

  Future<void> _show(
    InstallSource source, {
    String? version,
    String releaseUrl = '',
  }) async {
    final action = await showUpdateSheet(
      context,
      source: source,
      version: _label(version),
      currentVersion: _label(AppBuild.label),
    );
    if (!mounted) return;
    switch (action) {
      case UpdateAction.changelog:
        context.pushNamed(AppRoutes.changelog);
      case UpdateAction.update:
        await _openStore(source, releaseUrl);
      case UpdateAction.skip:
      case null:
        break;
    }
  }

  /// A version the way the prompt shows it — `v26.5`, whether or not the tag
  /// carried the `v` — or null for none.
  static String? _label(String? version) {
    if (version == null || version.isEmpty) return null;
    return version.startsWith('v') ? version : 'v$version';
  }

  Future<void> _openStore(InstallSource source, String releaseUrl) async {
    final destination = updateDestinationFor(source, releaseUrl: releaseUrl);
    for (final url in {destination.scheme, destination.web}) {
      try {
        if (await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        )) {
          return;
        }
        // `false` means nothing handled it — the store app isn't installed.
        Log.warning('update: $url was not handled');
      } catch (error, stackTrace) {
        Log.handle(error, stackTrace, 'open update destination $url');
      }
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
