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
import 'package:dpip/shared/widgets/permission/permission_readings.dart';
import 'package:dpip/shared/widgets/permission/permission_row.dart';
import 'package:dpip/shared/widgets/permission/permission_settings_sheet.dart';
import 'package:dpip/shared/widgets/permission/urgent_notification_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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

  UrgentNotificationStatus? _urgent;
  PermissionReadings _readings = const PermissionReadings();

  PermissionItem? _busy;

  /// Which urgent channel is being opened. The section holds several rows that
  /// share one [PermissionItem], so without this every channel in it would
  /// spin while one of them is being changed.
  String? _busyUrgentChannel;

  /// The channel the user opened settings for and came back from unchanged.
  /// Per channel for the same reason as [_busyUrgentChannel].
  String? _unchangedUrgentChannel;
  PermissionItem? _awaitingReturn;
  PermissionItem? _feedbackItem;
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
  Future<void> _recheck(PermissionItem? item) => item == PermissionItem.urgent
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

  Future<void> _refresh({PermissionItem? feedbackFor}) async {
    final epoch = ++_refreshEpoch;
    Log.debug('permission: refreshing');
    final notifications = context.read<NotificationService>();
    final location = context.read<LocationService>();
    // Read one after the other, in this order.
    final notify = await notifications.isAllowed();
    final critical = Platform.isIOS
        ? await notifications.criticalAllowed()
        : false;
    final urgent = Platform.isAndroid ? await _urgentSettings.status() : null;
    final readings = PermissionReadings(
      notify: notify,
      critical: critical,
      location: await location.granted(),
      background: await location.backgroundGranted(),
      battery: Platform.isAndroid ? await _battery.isIgnoring() : true,
      unusedApp: await _unusedApp.status(),
      execution: await _execution.status(),
    );
    if (!mounted || epoch != _refreshEpoch) return;
    Log.info(
      'permission state: notify=$notify critical=$critical '
      'urgent=${urgent?.allBypass} '
      'location=${readings.location} background=${readings.background} '
      'battery=${readings.battery} unusedApp=${readings.unusedApp.name} '
      'bgExec=${readings.execution.restricted ? "restricted" : "ok"} '
      'bucket=${readings.execution.standbyBucket} '
      'vendor=${readings.execution.manufacturer}',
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
    if (feedbackFor == PermissionItem.liveActivities ||
        _feedbackItem == PermissionItem.liveActivities) {
      await healthRead;
      if (!mounted || epoch != _refreshEpoch) return;
    } else {
      unawaited(healthRead);
    }
    final liveActivities = health.liveActivitiesAllowed;
    final satisfied = readings.satisfies(
      feedbackFor,
      liveActivities: liveActivities,
    );
    setState(() {
      _readings = readings;
      _urgent = urgent;
      _unchangedUrgentChannel = urgentUnchangedHint(
        _unchangedUrgentChannel,
        urgent,
      );
      _busy = null;
      _busyUrgentChannel = null;
      _awaitingReturn = null;
      if (feedbackFor == PermissionItem.vendor) {
        _feedbackItem = feedbackFor;
        _feedback = PermissionRowFeedback.verifyManually;
      } else if (feedbackFor != null) {
        _feedbackItem = satisfied ? null : feedbackFor;
        _feedback = satisfied ? null : PermissionRowFeedback.stillNeeded;
      } else if (_feedbackItem != null &&
          readings.satisfies(_feedbackItem, liveActivities: liveActivities)) {
        _feedbackItem = null;
        _feedback = null;
      }
    });
    widget.onChanged?.call(
      PermissionState(
        notify: notify,
        critical: critical,
        location: readings.location,
        background: readings.background,
        battery: readings.battery,
      ),
    );
  }

  void _begin(PermissionItem item) {
    setState(() {
      _busy = item;
      if (item == PermissionItem.urgent) _unchangedUrgentChannel = null;
      if (_feedbackItem == item) {
        _feedbackItem = null;
        _feedback = null;
      }
    });
  }

  void _cancel(PermissionItem item) {
    if (!mounted || _busy != item) return;
    setState(() {
      _busy = null;
      _busyUrgentChannel = null;
    });
  }

  Future<bool> _leaveForSettings(
    PermissionItem item,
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
    PermissionItem item,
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
      PermissionItem.notify,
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
      PermissionItem.critical,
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
      PermissionItem.urgent,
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
      PermissionItem.location,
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
      PermissionItem.background,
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
    const item = PermissionItem.battery;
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
      PermissionItem.unusedApp,
      l10n.onboardingPermUnusedApp,
      PermissionSettingsGuide(instruction: instruction),
      _unusedApp.openSettings,
    );
  }

  Future<void> _openGuidedSettings(
    PermissionItem item,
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
      PermissionItem.execution,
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
      PermissionItem.vendor,
      l10n.onboardingPermVendorPower,
      PermissionSettingsGuide(
        instruction: l10n.permissionGuideVendorPower(_readings.vendorName),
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
          ? PermissionItem.liveActivitiesOff
          : PermissionItem.liveActivities,
      prompt.what,
      prompt.guide,
      health.openLiveActivitySettings,
      title: prompt.title,
      message: prompt.message,
    );
  }

  bool _loading(PermissionItem item) => _busy == item;

  PermissionRowFeedback? _rowFeedback(PermissionItem item) =>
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
        ..._notificationRows(l10n),
        const SizedBox(height: AppSpacing.sm),
        ..._locationRows(l10n),
        ..._backgroundExecutionRows(l10n),
        if (Platform.isAndroid) ...[
          const SizedBox(height: AppSpacing.sm),
          ..._androidPowerRows(l10n),
        ],
        if (liveActivities != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _liveActivitiesRow(
            l10n,
            granted: liveActivities,
            liveUpdate: liveUpdate,
          ),
        ],
      ],
    );
  }

  List<Widget> _notificationRows(AppLocalizations l10n) => [
    PermissionRow(
      icon: Icons.notifications_active_outlined,
      title: l10n.onboardingPermNotify,
      description: l10n.onboardingPermNotifyDesc,
      granted: _readings.notify,
      loading: _loading(PermissionItem.notify),
      blocked: _busy != null,
      feedback: _rowFeedback(PermissionItem.notify),
      onGrant: _grantNotify,
    ),
    if (Platform.isIOS) ...[
      const SizedBox(height: AppSpacing.sm),
      PermissionRow(
        icon: Icons.notification_important_outlined,
        title: l10n.onboardingPermCritical,
        description: l10n.onboardingPermCriticalDesc,
        granted: _readings.critical,
        loading: _loading(PermissionItem.critical),
        blocked: _busy != null,
        feedback: _rowFeedback(PermissionItem.critical),
        onGrant: _grantCritical,
      ),
    ],
    if (Platform.isAndroid && _urgent?.channelSettingsSupported == true) ...[
      const SizedBox(height: AppSpacing.sm),
      UrgentNotificationSection(
        status: _urgent!,
        title: l10n.onboardingPermUrgentAndroid,
        description: l10n.onboardingPermUrgentAndroidDesc,
        loadingChannelId: _loading(PermissionItem.urgent)
            ? _busyUrgentChannel
            : null,
        unchangedChannelId: _unchangedUrgentChannel,
        blocked: _busy != null,
        onOpen: _openUrgentSettings,
      ),
    ],
  ];

  List<Widget> _locationRows(AppLocalizations l10n) => [
    PermissionRow(
      icon: Icons.location_on_outlined,
      title: l10n.onboardingPermLocation,
      description: l10n.onboardingPermLocationDesc,
      granted: _readings.location,
      loading: _loading(PermissionItem.location),
      blocked: _busy != null,
      feedback: _rowFeedback(PermissionItem.location),
      onGrant: _grantLocation,
    ),
    const SizedBox(height: AppSpacing.sm),
    // Background ("Always") — a separate step, unlocked once foreground is on.
    PermissionRow(
      icon: Icons.my_location_outlined,
      title: l10n.onboardingPermBackground,
      description: l10n.onboardingPermBackgroundDesc,
      granted: _readings.background,
      loading: _loading(PermissionItem.background),
      blocked: _busy != null,
      feedback: _rowFeedback(PermissionItem.background),
      onGrant: _readings.location ? _grantBackground : null,
    ),
  ];

  /// Not a permission and not optional: the OS can refuse to run this
  /// app's background work while every grant above still reads "granted".
  /// On iOS it is the sharpest failure on the page — with Background App
  /// Refresh off, no significant-change or region event is delivered at
  /// all, so the location spine reports itself armed and never fires.
  /// Hidden until the platform answers, and hidden when a management
  /// profile owns the switch, because then there is nothing to tap.
  List<Widget> _backgroundExecutionRows(AppLocalizations l10n) => [
    if (_readings.execution.known && !_readings.execution.lockedByPolicy) ...[
      const SizedBox(height: AppSpacing.sm),
      PermissionRow(
        icon: Icons.play_circle_outline,
        title: l10n.onboardingPermBackgroundExec,
        description: l10n.onboardingPermBackgroundExecDesc,
        granted: !_readings.execution.restricted,
        loading: _loading(PermissionItem.execution),
        blocked: _busy != null,
        feedback: _rowFeedback(PermissionItem.execution),
        settingsAction: true,
        onGrant: _openExecutionSettings,
      ),
    ],
  ];

  /// What Android's power management does to an app that is not open.
  List<Widget> _androidPowerRows(AppLocalizations l10n) => [
    PermissionRow(
      icon: Icons.battery_saver_outlined,
      title: l10n.onboardingPermBattery,
      description: l10n.onboardingPermBatteryDesc,
      granted: _readings.battery,
      loading: _loading(PermissionItem.battery),
      blocked: _busy != null,
      feedback: _rowFeedback(PermissionItem.battery),
      onGrant: _grantBattery,
    ),
    // Hidden where the platform cannot answer — a device too old for the
    // API, or without the Play services that back-port it, has nothing
    // the user could change, and an un-actionable warning on a disaster
    // app's permission page is worse than no row at all.
    if (_readings.unusedApp != UnusedAppRestrictions.unavailable) ...[
      const SizedBox(height: AppSpacing.sm),
      PermissionRow(
        icon: Icons.hotel_outlined,
        title: l10n.onboardingPermUnusedApp,
        description: l10n.onboardingPermUnusedAppDesc,
        granted: _readings.unusedApp == UnusedAppRestrictions.exempt,
        loading: _loading(PermissionItem.unusedApp),
        blocked: _busy != null,
        feedback: _rowFeedback(PermissionItem.unusedApp),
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
    if (_readings.execution.vendorManaged) ...[
      const SizedBox(height: AppSpacing.sm),
      PermissionRow(
        icon: Icons.factory_outlined,
        title: l10n.onboardingPermVendorPower,
        description: l10n.onboardingPermVendorPowerDesc(_readings.vendorName),
        granted: false,
        advisory: true,
        loading: _loading(PermissionItem.vendor),
        blocked: _busy != null,
        feedback: _rowFeedback(PermissionItem.vendor),
        settingsAction: true,
        onGrant: _openVendorSettings,
      ),
    ],
  ];

  /// Last, because it is the one row here that an alert does not depend
  /// on: with it off the notification still arrives, and only the Lock
  /// Screen and Dynamic Island — or, on Android, the status-bar —
  /// presentation is lost. It is not part of
  /// [PermissionHealth.needsAttention] for the same reason. On, it offers
  /// the way off too: the backend starts one for every township on every
  /// warning, and the system switch is the only one there is.
  Widget _liveActivitiesRow(
    AppLocalizations l10n, {
    required bool granted,
    required bool liveUpdate,
  }) => PermissionRow(
    icon: liveUpdate
        ? Icons.timer_outlined
        : Icons.screen_lock_portrait_outlined,
    title: liveUpdate
        ? l10n.permissionLiveUpdate
        : l10n.permissionLiveActivities,
    description: liveUpdate
        ? l10n.permissionLiveUpdateDesc
        : l10n.permissionLiveActivitiesDesc,
    granted: granted,
    loading:
        _loading(PermissionItem.liveActivities) ||
        _loading(PermissionItem.liveActivitiesOff),
    blocked: _busy != null,
    feedback: _rowFeedback(PermissionItem.liveActivities),
    settingsAction: true,
    onGrant: () => _openLiveActivitySettings(turnOff: false),
    onTurnOff: () => _openLiveActivitySettings(turnOff: true),
  );
}
