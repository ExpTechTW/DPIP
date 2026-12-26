/// The permission checklist: one row per grant, each showing its state and
/// offering the only action that can still change it.
///
/// Shared because it is read twice — once during onboarding, and later from
/// **更多 → 權限檢查**, where it is the answer to "why did I not get an alert".
/// A checklist that only exists on first launch is a checklist nobody can
/// consult on the day it matters.
///
/// Every row goes through the same path: ask, and when the system will not ask
/// again, say so and offer to open its settings. Both platforms prompt once, so
/// a row that only re-requests is a button that visibly does nothing — which is
/// how this screen used to dead-end.
library;

import 'dart:async';
import 'dart:io';

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_service.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/notifications/channels/urgent_notification_settings.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/permissions/permission_outcome.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/background/background_execution.dart';
import 'package:dpip/core/platform/background/battery_optimization.dart';
import 'package:dpip/core/platform/background/unused_app_restrictions.dart';
import 'package:dpip/core/platform/live_activity/live_activity_authorization.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/permission/permission_settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _PermissionItem {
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

enum PermissionRowFeedback { stillNeeded, verifyManually }

/// What the checklist currently sees, so a host can react to it — onboarding
/// nudges before finishing, the standalone page shows a summary.
class PermissionState {
  const PermissionState({
    required this.notify,
    required this.critical,
    required this.location,
    required this.background,
    required this.battery,
  });

  final bool notify;
  final bool critical;
  final bool location;
  final bool background;
  final bool battery;

  /// The two that localized alerting cannot work without.
  bool get essentialsGranted => notify && location;
}

class PermissionChecklist extends StatefulWidget {
  const PermissionChecklist({
    super.key,
    this.onChanged,
    this.showLiveActivities = false,
  });

  /// Called after every re-check, so the host can update around it.
  final ValueChanged<PermissionState>? onChanged;

  /// Whether to include the Live Activities row (iOS 18+; hidden elsewhere
  /// either way). Onboarding leaves it off: every other row there decides
  /// whether an alert arrives, and this one only decides how it is shown. The
  /// switch also starts on, so on a first launch the row could only ever be a
  /// tick. The 權限檢查 page turns it on — that is where someone looks once
  /// the Lock Screen has stopped showing an alert.
  final bool showLiveActivities;

  @override
  State<PermissionChecklist> createState() => _PermissionChecklistState();
}

class _PermissionChecklistState extends State<PermissionChecklist>
    with WidgetsBindingObserver {
  final BatteryOptimization _battery = BatteryOptimization();
  final UnusedAppRestrictionsService _unusedApp =
      UnusedAppRestrictionsService();
  final BackgroundExecutionService _execution = BackgroundExecutionService();

  /// The urgent channels as the user's volume choice routes them: the twin
  /// an alert really rings on is the one whose Do Not Disturb matters.
  late final UrgentNotificationSettings _urgentSettings =
      UrgentNotificationSettings(
        null,
        context.read<NotificationService>().alertVolumes.channelKeyFor,
      );

  bool _notify = false;
  bool _critical = false;
  UrgentNotificationStatus? _urgent;
  bool _location = false;
  bool _background = false;
  bool _batteryOk = false;

  /// Whether Android will hibernate the app and revoke its permissions.
  /// Starts at [UnusedAppRestrictions.unavailable] so the row stays hidden
  /// until the platform has actually answered — showing a warning for one
  /// frame on a device that turns out to be exempt is worse than showing it
  /// a frame late.
  UnusedAppRestrictions _unusedAppStatus = UnusedAppRestrictions.unavailable;

  /// Whether the OS will run background work at all, and what the vendor adds
  /// on top. Starts unknown for the same reason as above — every field defaults
  /// to the healthy answer, so nothing is accused before the platform speaks.
  BackgroundExecutionStatus _executionStatus =
      const BackgroundExecutionStatus();

  _PermissionItem? _busy;

  /// Which urgent channel is being opened. The section holds several rows that
  /// share one [_PermissionItem], so without this every channel in it would
  /// spin while one of them is being changed.
  String? _busyUrgentChannel;

  /// The channel the user opened settings for and came back from unchanged.
  /// Per channel for the same reason as [_busyUrgentChannel].
  String? _unchangedUrgentChannel;
  _PermissionItem? _awaitingReturn;
  _PermissionItem? _feedbackItem;
  PermissionRowFeedback? _feedback;
  int _refreshEpoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Every grant that cannot be made in-app is made in system settings, so
    // coming back is the moment to look again.
    if (state != AppLifecycleState.resumed) return;
    unawaited(_recheck(_awaitingReturn));
  }

  /// Re-reads what coming back from a system screen can have changed.
  ///
  /// Every item but the urgent channels gets the whole page: the grants there
  /// gate each other, and Settings can revoke one while granting another. A Do
  /// Not Disturb channel gates nothing — it is a preference on one channel — so
  /// it re-reads only itself. The full sweep is a dozen platform round trips
  /// and repaints every row, which reads as the page re-checking the lot after
  /// a single toggle.
  Future<void> _recheck(_PermissionItem? item) => item == _PermissionItem.urgent
      ? _refreshUrgentChannels()
      : _refresh(feedbackFor: item);

  Future<void> _refreshUrgentChannels() async {
    final epoch = ++_refreshEpoch;
    final opened = _busyUrgentChannel;
    final urgent = await _urgentSettings.status();
    if (!mounted || epoch != _refreshEpoch) return;
    Log.info('permission state: urgent=${urgent.allBypass}');
    setState(() {
      _urgent = urgent;
      _unchangedUrgentChannel = urgentUnchangedHint(opened, urgent);
      _busy = null;
      _busyUrgentChannel = null;
      _awaitingReturn = null;
    });
  }

  Future<void> _refresh({_PermissionItem? feedbackFor}) async {
    final epoch = ++_refreshEpoch;
    Log.debug('permission: refreshing');
    final notifications = context.read<NotificationService>();
    final location = context.read<LocationService>();
    final notify = await notifications.isAllowed();
    final critical = Platform.isIOS
        ? await notifications.criticalAllowed()
        : false;
    final urgent = Platform.isAndroid ? await _urgentSettings.status() : null;
    final locationGranted = await location.granted();
    final backgroundGranted = await location.backgroundGranted();
    final batteryOk = Platform.isAndroid ? await _battery.isIgnoring() : true;
    final unusedApp = await _unusedApp.status();
    final execution = await _execution.status();
    if (!mounted || epoch != _refreshEpoch) return;
    Log.info(
      'permission state: notify=$notify critical=$critical '
      'urgent=${urgent?.allBypass} '
      'location=$locationGranted background=$backgroundGranted '
      'battery=$batteryOk unusedApp=${unusedApp.name} '
      'bgExec=${execution.restricted ? "restricted" : "ok"} '
      'bucket=${execution.standbyBucket} vendor=${execution.manufacturer}',
    );
    // The shell's badge reads PermissionHealth, not this widget's private copy,
    // so without this the page would show a fresh grant while the dot stayed
    // up — the two surfaces disagreeing about the same fact.
    final health = context.read<PermissionHealth>();
    final healthRead = health.refresh();
    // The Live Activities row has no private copy: it renders PermissionHealth's
    // own reading. So judging that row's feedback has to wait for the read just
    // started, or it would be judged on the state from before the trip to
    // Settings. Every other row's state is already in hand.
    if (feedbackFor == _PermissionItem.liveActivities ||
        _feedbackItem == _PermissionItem.liveActivities) {
      await healthRead;
      if (!mounted || epoch != _refreshEpoch) return;
    } else {
      unawaited(healthRead);
    }
    final liveActivities = health.liveActivitiesAllowed;
    final satisfied = _isSatisfied(
      feedbackFor,
      notify: notify,
      critical: critical,
      location: locationGranted,
      background: backgroundGranted,
      execution: execution,
      battery: batteryOk,
      unusedApp: unusedApp,
      liveActivities: liveActivities,
    );
    setState(() {
      _notify = notify;
      _critical = critical;
      _urgent = urgent;
      _location = locationGranted;
      _background = backgroundGranted;
      _batteryOk = batteryOk;
      _unusedAppStatus = unusedApp;
      _executionStatus = execution;
      _unchangedUrgentChannel = urgentUnchangedHint(
        _unchangedUrgentChannel,
        urgent,
      );
      _busy = null;
      _busyUrgentChannel = null;
      _awaitingReturn = null;
      if (feedbackFor == _PermissionItem.vendor) {
        _feedbackItem = feedbackFor;
        _feedback = PermissionRowFeedback.verifyManually;
      } else if (feedbackFor != null) {
        _feedbackItem = satisfied ? null : feedbackFor;
        _feedback = satisfied ? null : PermissionRowFeedback.stillNeeded;
      } else if (_feedbackItem != null &&
          _isSatisfied(
            _feedbackItem,
            notify: notify,
            critical: critical,
            location: locationGranted,
            background: backgroundGranted,
            execution: execution,
            battery: batteryOk,
            unusedApp: unusedApp,
            liveActivities: liveActivities,
          )) {
        _feedbackItem = null;
        _feedback = null;
      }
    });
    widget.onChanged?.call(
      PermissionState(
        notify: notify,
        critical: critical,
        location: locationGranted,
        background: backgroundGranted,
        battery: batteryOk,
      ),
    );
  }

  bool _isSatisfied(
    _PermissionItem? item, {
    required bool notify,
    required bool critical,
    required bool location,
    required bool background,
    required BackgroundExecutionStatus execution,
    required bool battery,
    required UnusedAppRestrictions unusedApp,
    required bool? liveActivities,
  }) => switch (item) {
    _PermissionItem.notify => notify,
    _PermissionItem.critical => critical,
    // The section is many channels behind one item, so a single verdict cannot
    // say anything useful about it. Its feedback is per channel instead, in
    // [urgentUnchangedHint], and it never reaches here: [_recheck] routes the
    // urgent item away from this sweep.
    _PermissionItem.urgent => true,
    _PermissionItem.location => location,
    _PermissionItem.background => background,
    _PermissionItem.execution => !execution.restricted,
    _PermissionItem.battery => battery,
    _PermissionItem.unusedApp => unusedApp == UnusedAppRestrictions.exempt,
    // Null is "does not apply", and a row that no longer applies has nothing
    // left to ask for.
    _PermissionItem.liveActivities => liveActivities != false,
    _PermissionItem.liveActivitiesOff => true,
    _PermissionItem.vendor || null => false,
  };

  void _begin(_PermissionItem item) {
    setState(() {
      _busy = item;
      if (item == _PermissionItem.urgent) _unchangedUrgentChannel = null;
      if (_feedbackItem == item) {
        _feedbackItem = null;
        _feedback = null;
      }
    });
  }

  void _cancel(_PermissionItem item) {
    if (!mounted || _busy != item) return;
    setState(() {
      _busy = null;
      _busyUrgentChannel = null;
    });
  }

  Future<bool> _leaveForSettings(
    _PermissionItem item,
    Future<bool> Function() openSettings,
  ) async {
    _awaitingReturn = item;
    final opened = await openSettings();
    if (!opened && mounted && _awaitingReturn == item) {
      _awaitingReturn = null;
    }
    return opened;
  }

  /// Asks for a permission, and when the system will not ask again, says so
  /// and offers to open its settings.
  Future<void> _grant(
    _PermissionItem item,
    Future<PermissionOutcome> Function() request,
    Future<bool> Function() openSettings,
    String what,
    Future<PermissionSettingsGuide> Function() guide,
  ) async {
    // Logged end to end. A permission row that appears to do nothing has
    // several indistinguishable causes — the tap never arrived, the request
    // returned "granted" or "denied" so no dialog was due, the plugin never
    // answered, or something threw and the unawaited future swallowed it — and
    // none of them leave a trace by default.
    Log.info('permission[$what]: tapped');
    _begin(item);
    try {
      final outcome = await request();
      Log.info('permission[$what]: outcome = ${outcome.name}');
      if (!mounted) {
        Log.warning('permission[$what]: page gone before the outcome landed');
        return;
      }
      if (outcome == PermissionOutcome.needsSettings) {
        final settingsGuide = await guide();
        if (!mounted) return;
        _begin(item);
        var attempted = false;
        final opened = await promptForSystemSettings(
          context,
          what: what,
          guide: settingsGuide,
          openSettings: () {
            attempted = true;
            return _leaveForSettings(item, openSettings);
          },
        );
        if (!opened) {
          if (attempted) {
            await _refresh(feedbackFor: item);
          } else {
            _cancel(item);
          }
        }
        return;
      }
    } catch (error, stackTrace) {
      // Nothing awaits this handler, so without catching here an async failure
      // becomes an unhandled zone error and the button is simply inert.
      Log.handle(error, stackTrace, 'permission[$what]');
    }
    if (mounted) await _refresh();
  }

  Future<void> _grantNotify() {
    final notifications = context.read<NotificationService>();
    final l10n = AppLocalizations.of(context);
    return _grant(
      _PermissionItem.notify,
      notifications.requestPermission,
      notifications.openSystemSettings,
      l10n.onboardingPermNotify,
      () async => PermissionSettingsGuide(
        instruction: l10n.permissionGuideNotification,
      ),
    );
  }

  /// The critical alert is a separate iOS grant, so it needs its own request —
  /// asking for it as part of the ordinary one meant the row did nothing once
  /// notifications were already allowed.
  ///
  /// It can also be refused with no prompt at all, because it depends on an
  /// entitlement Apple grants per team; the dialog is then the only thing that
  /// tells the user anything happened.
  Future<void> _grantCritical() {
    final notifications = context.read<NotificationService>();
    final l10n = AppLocalizations.of(context);
    return _grant(
      _PermissionItem.critical,
      notifications.requestCritical,
      notifications.openSystemSettings,
      l10n.onboardingPermCritical,
      () async => PermissionSettingsGuide(
        instruction: l10n.permissionGuideNotification,
      ),
    );
  }

  Future<void> _openUrgentSettings(
    UrgentNotificationChannelStatus target,
  ) async {
    final channelId = target.channelId;
    if (channelId == null) return;
    final l10n = AppLocalizations.of(context);
    _busyUrgentChannel = channelId;
    await _openGuidedSettings(
      _PermissionItem.urgent,
      l10n.onboardingPermUrgentAndroid,
      PermissionSettingsGuide(instruction: l10n.permissionGuideUrgentAndroid),
      () async {
        final destination = await _urgentSettings.openChannelSettings(
          channelId,
        );
        Log.info('permission[urgent notification]: opened $destination');
        return destination != 'none';
      },
    );
  }

  // Foreground location only. Background ("Always") is a SEPARATE step —
  // Android 11+ silently denies both if they're requested in the same gesture.
  Future<void> _grantLocation() {
    final location = context.read<LocationService>();
    final l10n = AppLocalizations.of(context);
    return _grant(
      _PermissionItem.location,
      location.requestPermission,
      location.openSettings,
      l10n.onboardingPermLocation,
      () async => PermissionSettingsGuide(
        instruction: l10n.permissionGuideForegroundLocation,
      ),
    );
  }

  // Background ("Always"): only meaningful after foreground is granted. The
  // system offers it in place — iOS's "Change to Always Allow" prompt, Android
  // 11+'s own location page — and only once that has been used up does this
  // end in the dialog that sends the user to Settings.
  Future<void> _grantBackground() {
    final location = context.read<LocationService>();
    final l10n = AppLocalizations.of(context);
    return _grant(
      _PermissionItem.background,
      location.requestBackground,
      location.openSettings,
      l10n.onboardingPermBackground,
      () async {
        final option =
            await backgroundLocationOptionLabel() ??
            l10n.permissionBackgroundLocationOption;
        return PermissionSettingsGuide(
          instruction: l10n.permissionGuideBackgroundLocation(option),
        );
      },
    );
  }

  Future<void> _grantBattery() async {
    const item = _PermissionItem.battery;
    _begin(item);
    final opened = await _leaveForSettings(item, _battery.request);
    if (!opened && mounted) await _refresh(feedbackFor: item);
  }

  Future<void> _exemptUnusedApp() async {
    final l10n = AppLocalizations.of(context);
    final instruction = switch (await _unusedApp.guide()) {
      UnusedAppSettingsGuide.pause => l10n.permissionGuideUnusedPause,
      UnusedAppSettingsGuide.freeSpace => l10n.permissionGuideUnusedFreeSpace,
      UnusedAppSettingsGuide.revoke => l10n.permissionGuideUnusedRevoke,
      UnusedAppSettingsGuide.playProtect =>
        l10n.permissionGuideUnusedPlayProtect,
    };
    await _openGuidedSettings(
      _PermissionItem.unusedApp,
      l10n.onboardingPermUnusedApp,
      PermissionSettingsGuide(instruction: instruction),
      _unusedApp.openSettings,
    );
  }

  /// The manufacturer as a person would write it. `Build.MANUFACTURER` is not
  /// display text — it arrives as `samsung`, `HUAWEI`, `Xiaomi` — and this
  /// string is read inside a sentence, so it is title-cased rather than shown
  /// raw. Multi-word names keep every word capitalised.
  String get _vendorName {
    final raw = _executionStatus.manufacturer?.trim() ?? '';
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

  Future<void> _openGuidedSettings(
    _PermissionItem item,
    String what,
    PermissionSettingsGuide guide,
    Future<bool> Function() openSettings, {
    String? title,
    String? message,
  }) async {
    _begin(item);
    var attempted = false;
    final opened = await promptForSystemSettings(
      context,
      what: what,
      guide: guide,
      title: title,
      message: message,
      openSettings: () {
        attempted = true;
        return _leaveForSettings(item, openSettings);
      },
    );
    if (opened || !mounted) return;
    if (attempted) {
      await _recheck(item);
    } else {
      _cancel(item);
    }
  }

  Future<void> _openExecutionSettings() {
    final l10n = AppLocalizations.of(context);
    return _openGuidedSettings(
      _PermissionItem.execution,
      l10n.onboardingPermBackgroundExec,
      PermissionSettingsGuide(
        instruction: l10n.permissionGuideBackgroundExecution,
      ),
      () async {
        final opened = await _execution.openSystemSettings();
        Log.info('permission[background execution]: opened $opened');
        return opened != 'none';
      },
    );
  }

  Future<void> _openVendorSettings() {
    final l10n = AppLocalizations.of(context);
    return _openGuidedSettings(
      _PermissionItem.vendor,
      l10n.onboardingPermVendorPower,
      PermissionSettingsGuide(
        instruction: l10n.permissionGuideVendorPower(_vendorName),
      ),
      () async {
        final opened = await _execution.openOemSettings();
        Log.info('permission[vendor power]: opened $opened');
        return opened != 'none';
      },
    );
  }

  /// The live presentation has no request API and no switch in the app — it
  /// lives only in the system settings — so both ways go straight to the
  /// guided trip there: on when it is off, off ([turnOff]) when it is on.
  Future<void> _openLiveActivitySettings({required bool turnOff}) {
    final health = context.read<PermissionHealth>();
    final prompt = livePresentationPrompt(
      AppLocalizations.of(context),
      health.livePresentation,
      turnOff: turnOff,
    );
    return _openGuidedSettings(
      turnOff
          ? _PermissionItem.liveActivitiesOff
          : _PermissionItem.liveActivities,
      prompt.what,
      prompt.guide,
      health.openLiveActivitySettings,
      title: prompt.title,
      message: prompt.message,
    );
  }

  bool _loading(_PermissionItem item) => _busy == item;

  PermissionRowFeedback? _rowFeedback(_PermissionItem item) =>
      _feedbackItem == item ? _feedback : null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Watched, not copied: PermissionHealth re-reads on every return to the
    // foreground and after every [_refresh], and this row has no read of its
    // own. Null — not applicable, or not read yet — hides it.
    final liveActivities = context.select<PermissionHealth, bool?>(
      (health) =>
          widget.showLiveActivities ? health.liveActivitiesAllowed : null,
    );
    final liveUpdate = context.select<PermissionHealth, bool>(
      (health) => health.livePresentation == LivePresentation.liveUpdate,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PermissionRow(
          icon: Icons.notifications_active_outlined,
          title: l10n.onboardingPermNotify,
          description: l10n.onboardingPermNotifyDesc,
          granted: _notify,
          loading: _loading(_PermissionItem.notify),
          blocked: _busy != null,
          feedback: _rowFeedback(_PermissionItem.notify),
          onGrant: _grantNotify,
        ),
        if (Platform.isIOS) ...[
          const SizedBox(height: AppSpacing.sm),
          PermissionRow(
            icon: Icons.notification_important_outlined,
            title: l10n.onboardingPermCritical,
            description: l10n.onboardingPermCriticalDesc,
            granted: _critical,
            loading: _loading(_PermissionItem.critical),
            blocked: _busy != null,
            feedback: _rowFeedback(_PermissionItem.critical),
            onGrant: _grantCritical,
          ),
        ],
        if (Platform.isAndroid &&
            _urgent?.channelSettingsSupported == true) ...[
          const SizedBox(height: AppSpacing.sm),
          UrgentNotificationSection(
            status: _urgent!,
            title: l10n.onboardingPermUrgentAndroid,
            description: l10n.onboardingPermUrgentAndroidDesc,
            loadingChannelId: _loading(_PermissionItem.urgent)
                ? _busyUrgentChannel
                : null,
            unchangedChannelId: _unchangedUrgentChannel,
            blocked: _busy != null,
            onOpen: _openUrgentSettings,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        PermissionRow(
          icon: Icons.location_on_outlined,
          title: l10n.onboardingPermLocation,
          description: l10n.onboardingPermLocationDesc,
          granted: _location,
          loading: _loading(_PermissionItem.location),
          blocked: _busy != null,
          feedback: _rowFeedback(_PermissionItem.location),
          onGrant: _grantLocation,
        ),
        const SizedBox(height: AppSpacing.sm),
        // Background ("Always") — a separate step, unlocked once foreground is on.
        PermissionRow(
          icon: Icons.my_location_outlined,
          title: l10n.onboardingPermBackground,
          description: l10n.onboardingPermBackgroundDesc,
          granted: _background,
          loading: _loading(_PermissionItem.background),
          blocked: _busy != null,
          feedback: _rowFeedback(_PermissionItem.background),
          onGrant: _location ? _grantBackground : null,
        ),
        // Not a permission and not optional: the OS can refuse to run this
        // app's background work while every grant above still reads "granted".
        // On iOS it is the sharpest failure on the page — with Background App
        // Refresh off, no significant-change or region event is delivered at
        // all, so the location spine reports itself armed and never fires.
        // Hidden until the platform answers, and hidden when a management
        // profile owns the switch, because then there is nothing to tap.
        if (_executionStatus.known && !_executionStatus.lockedByPolicy) ...[
          const SizedBox(height: AppSpacing.sm),
          PermissionRow(
            icon: Icons.play_circle_outline,
            title: l10n.onboardingPermBackgroundExec,
            description: l10n.onboardingPermBackgroundExecDesc,
            granted: !_executionStatus.restricted,
            loading: _loading(_PermissionItem.execution),
            blocked: _busy != null,
            feedback: _rowFeedback(_PermissionItem.execution),
            settingsAction: true,
            onGrant: _openExecutionSettings,
          ),
        ],
        if (Platform.isAndroid) ...[
          const SizedBox(height: AppSpacing.sm),
          PermissionRow(
            icon: Icons.battery_saver_outlined,
            title: l10n.onboardingPermBattery,
            description: l10n.onboardingPermBatteryDesc,
            granted: _batteryOk,
            loading: _loading(_PermissionItem.battery),
            blocked: _busy != null,
            feedback: _rowFeedback(_PermissionItem.battery),
            onGrant: _grantBattery,
          ),
          // Hidden where the platform cannot answer — a device too old for the
          // API, or without the Play services that back-port it, has nothing
          // the user could change, and an un-actionable warning on a disaster
          // app's permission page is worse than no row at all.
          if (_unusedAppStatus != UnusedAppRestrictions.unavailable) ...[
            const SizedBox(height: AppSpacing.sm),
            PermissionRow(
              icon: Icons.hotel_outlined,
              title: l10n.onboardingPermUnusedApp,
              description: l10n.onboardingPermUnusedAppDesc,
              granted: _unusedAppStatus == UnusedAppRestrictions.exempt,
              loading: _loading(_PermissionItem.unusedApp),
              blocked: _busy != null,
              feedback: _rowFeedback(_PermissionItem.unusedApp),
              settingsAction: true,
              onGrant: _exemptUnusedApp,
            ),
          ],
          // The manufacturer's own battery manager, which no API reports and
          // none exempts. Samsung puts an app it considers unused to sleep after
          // about three days — two orders of magnitude sooner than Android's own
          // hibernation — and Xiaomi, Huawei, OPPO and vivo each gate background
          // work behind an "auto-start" switch that is off by default. Advisory
          // because it is genuinely unmeasurable: a tick here would be a claim
          // the app cannot support, and a permanent warning would be worse.
          if (_executionStatus.vendorManaged) ...[
            const SizedBox(height: AppSpacing.sm),
            PermissionRow(
              icon: Icons.factory_outlined,
              title: l10n.onboardingPermVendorPower,
              description: l10n.onboardingPermVendorPowerDesc(_vendorName),
              granted: false,
              advisory: true,
              loading: _loading(_PermissionItem.vendor),
              blocked: _busy != null,
              feedback: _rowFeedback(_PermissionItem.vendor),
              settingsAction: true,
              onGrant: _openVendorSettings,
            ),
          ],
        ],
        // Last, because it is the one row here that an alert does not depend
        // on: with it off the notification still arrives, and only the Lock
        // Screen and Dynamic Island — or, on Android, the status-bar —
        // presentation is lost. It is not part of
        // [PermissionHealth.needsAttention] for the same reason. On, it offers
        // the way off too: the backend starts one for every township on every
        // warning, and the system switch is the only one there is.
        if (liveActivities != null) ...[
          const SizedBox(height: AppSpacing.sm),
          PermissionRow(
            icon: liveUpdate
                ? Icons.timer_outlined
                : Icons.screen_lock_portrait_outlined,
            title: liveUpdate
                ? l10n.permissionLiveUpdate
                : l10n.permissionLiveActivities,
            description: liveUpdate
                ? l10n.permissionLiveUpdateDesc
                : l10n.permissionLiveActivitiesDesc,
            granted: liveActivities,
            loading:
                _loading(_PermissionItem.liveActivities) ||
                _loading(_PermissionItem.liveActivitiesOff),
            blocked: _busy != null,
            feedback: _rowFeedback(_PermissionItem.liveActivities),
            settingsAction: true,
            onGrant: () => _openLiveActivitySettings(turnOff: false),
            onTurnOff: () => _openLiveActivitySettings(turnOff: true),
          ),
        ],
      ],
    );
  }
}

class PermissionRow extends StatelessWidget {
  const PermissionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onGrant,
    this.advisory = false,
    this.loading = false,
    this.blocked = false,
    this.settingsAction = false,
    this.feedback,
    this.onTurnOff,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;

  /// Grant handler; null disables the button (e.g. background before foreground).
  final Future<void> Function()? onGrant;

  /// A state the app cannot measure — it can only point at the screen where the
  /// user changes it. Such a row never shows a tick and never shows the
  /// unsatisfied styling, because both would be claims: a tick we cannot verify,
  /// or a permanent red mark for something that may already be fine. It offers
  /// the settings screen and says so, and [granted] is ignored.
  final bool advisory;
  final bool loading;
  final bool blocked;
  final bool settingsAction;
  final PermissionRowFeedback? feedback;

  /// A secondary action beside the tick: turning the thing off in the system
  /// settings. Only for a switch someone may well want off — the live
  /// presentation; every other granted row has nothing left to do.
  final Future<void> Function()? onTurnOff;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final feedbackText = switch (feedback) {
      PermissionRowFeedback.stillNeeded => l10n.permissionStillRequired,
      PermissionRowFeedback.verifyManually => l10n.permissionVerifyManually,
      null => null,
    };
    final feedbackColor = switch (feedback) {
      PermissionRowFeedback.stillNeeded => colors.error,
      PermissionRowFeedback.verifyManually => colors.tertiary,
      null => null,
    };
    final borderColor =
        feedbackColor ??
        (loading ? colors.primary : colors.outlineVariant.withValues(alpha: 0));
    final action = granted
        ? onTurnOff == null
              ? null
              : TextButton.icon(
                  onPressed: loading || blocked ? null : () => onTurnOff!(),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l10n.permissionTurnOff),
                )
        : onGrant == null
        ? null
        : settingsAction || advisory
        ? OutlinedButton.icon(
            onPressed: loading || blocked ? null : () => onGrant!(),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.permissionOpenSettings),
          )
        : FilledButton.tonal(
            onPressed: loading || blocked ? null : () => onGrant!(),
            child: Text(l10n.onboardingGrant),
          );
    return AnimatedContainer(
      duration: AppMotion.fast,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: AppRadius.medium,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: advisory ? colors.onSurfaceVariant : colors.primary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (feedbackText != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        feedbackText,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: feedbackColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: loading
                    ? SizedBox.square(
                        key: const ValueKey('loading'),
                        dimension: 24,
                        child: Semantics(
                          label: l10n.commonLoading,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    : granted
                    ? Icon(
                        Icons.check_circle,
                        key: const ValueKey('granted'),
                        color: colors.primary,
                      )
                    : feedback == PermissionRowFeedback.stillNeeded
                    ? Icon(
                        Icons.error_outline,
                        key: const ValueKey('stillNeeded'),
                        color: colors.error,
                      )
                    : const SizedBox.shrink(key: ValueKey('idle')),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}

/// Whether [channel] still deserves the "came back unchanged" hint.
///
/// The user went to that channel's settings to let it through Do Not Disturb;
/// finding the switch still off says the trip did not take. Like every other
/// row's feedback, it stands until the thing it asks for is done, and only on
/// the channel that was opened — the rest were never asked about.
@visibleForTesting
String? urgentUnchangedHint(String? channel, UrgentNotificationStatus? status) {
  if (channel == null || status == null) return null;
  final unchanged = status.channels.any(
    (each) =>
        each.channelId == channel &&
        each.state != UrgentNotificationChannelState.bypasses,
  );
  return unchanged ? channel : null;
}

/// The Android urgent-channel rows: one expandable section, one row per
/// channel the system actually has.
///
/// Public only so its per-channel states can be tested; the checklist is its
/// one real host.
@visibleForTesting
class UrgentNotificationSection extends StatelessWidget {
  const UrgentNotificationSection({
    required this.status,
    required this.title,
    required this.description,
    required this.loadingChannelId,
    required this.unchangedChannelId,
    required this.blocked,
    required this.onOpen,
  });

  final UrgentNotificationStatus status;
  final String title;
  final String description;

  /// The one channel being opened, if any. These rows share a
  /// [_PermissionItem], so a section-wide flag would spin all of them.
  final String? loadingChannelId;

  /// The one channel the user came back from without allowing it, if any.
  final String? unchangedChannelId;
  final bool blocked;
  final Future<void> Function(UrgentNotificationChannelStatus) onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final channels = status.channels
        .where((channel) => channel.channelId != null && channel.name != null)
        .toList(growable: false);
    if (!status.channelSettingsSupported || channels.isEmpty) {
      return const SizedBox.shrink();
    }

    // A channel that still follows Do Not Disturb is only visible once the
    // section is open, and collapsed is how it starts — so the header carries
    // a dot saying there is something inside to deal with. Announced for
    // screen readers, where a dot is otherwise silent.
    final attention = channels.any(
      (channel) => channel.state != UrgentNotificationChannelState.bypasses,
    );
    final headerIcon = Icon(
      Icons.priority_high_outlined,
      color: colors.primary,
    );

    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppRadius.medium,
      clipBehavior: Clip.antiAlias,
      // A ListTile reserves 40 for its leading and puts 16 beside it, so this
      // header would indent its title 24 further than every PermissionRow
      // above and below it. Stripping those back to the row's own icon width
      // and gap is what keeps the column of titles straight; the same goes for
      // the vertical padding, which is the row's, not the tile's.
      child: ListTileTheme.merge(
        minLeadingWidth: 0,
        horizontalTitleGap: AppSpacing.md,
        minVerticalPadding: 0,
        child: ExpansionTile(
          minTileHeight: 0,
          tilePadding: const EdgeInsets.all(AppSpacing.md),
          leading: attention
              ? Semantics(
                  label: l10n.permissionsAttention,
                  child: Badge(child: headerIcon),
                )
              : headerIcon,
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          children: [
            for (var index = 0; index < channels.length; index++) ...[
              if (index > 0) const SizedBox(height: AppSpacing.sm),
              PermissionRow(
                icon: Icons.notifications_active_outlined,
                title: channels[index].name!,
                description:
                    channels[index].state ==
                        UrgentNotificationChannelState.bypasses
                    ? l10n.urgentNotificationBypassesDnd
                    : l10n.urgentNotificationFollowsDnd,
                granted:
                    channels[index].state ==
                    UrgentNotificationChannelState.bypasses,
                loading:
                    loadingChannelId != null &&
                    channels[index].channelId == loadingChannelId,
                blocked: blocked,
                settingsAction: true,
                feedback:
                    unchangedChannelId != null &&
                        channels[index].channelId == unchangedChannelId
                    ? PermissionRowFeedback.stillNeeded
                    : null,
                onGrant: () => onOpen(channels[index]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
