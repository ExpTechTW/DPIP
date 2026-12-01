/// The notification-settings page: a preset picker, then the per-channel push
/// filters grouped by domain, each with the volume its alerts play on
/// (Android) — and, on an Android install whose alert channels an older
/// version created on the wrong volume, an entry saying so.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/location_mode.dart';
import 'package:dpip/core/notifications/alert_volumes.dart';
import 'package:dpip/core/notifications/notification_service.dart';
import 'package:dpip/core/notifications/plain_channels.dart';
import 'package:dpip/core/permissions/permission_health.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/live_activity_authorization.dart';
import 'package:dpip/features/notification/domain/notify_preset.dart';
import 'package:dpip/features/notification/domain/notify_repository.dart';
import 'package:dpip/features/notification/domain/notify_settings.dart';
import 'package:dpip/features/notification/presentation/notify_controller.dart';
import 'package:dpip/features/notification/presentation/notify_labels.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:dpip/shared/widgets/empty_view.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:dpip/shared/widgets/permission_settings_sheet.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

/// Lets the user tune each push channel's filter. Settings live server-side
/// (keyed by the device push token); every change round-trips through
/// [NotifyController] so the UI mirrors the backend. Without a token yet, or on
/// a load failure, the shared async-state views take over.
class NotifyPage extends StatelessWidget {
  const NotifyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<NotifyController>(
          create: (context) => NotifyController(
            context.read<NotifyRepository>(),
            context.read<NotificationService>().token,
          )..load(),
        ),
        // The volume each row's alerts play on: local to this phone, so it
        // changes at once and never waits for the server.
        ChangeNotifierProvider<AlertVolumes>.value(
          value: context.read<NotificationService>().alertVolumes,
        ),
        // Once per visit: a channel's volume cannot change while the app runs.
        FutureProvider<List<ChannelUsageMismatch>>(
          create: (context) =>
              context.read<NotificationService>().channelUsageMismatches(),
          initialData: const [],
        ),
      ],
      child: const _NotifyView(),
    );
  }
}

class _NotifyView extends StatelessWidget {
  const _NotifyView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = context.watch<NotifyController>();
    final unready = switch (controller.status) {
      NotifyLoadStatus.noToken => EmptyView(
        icon: Icons.notifications_off_outlined,
        message: l10n.notifyUnavailable,
      ),
      NotifyLoadStatus.loading => const LoadingView(),
      NotifyLoadStatus.error => ErrorView(
        detail: controller.failure?.message,
        onRetry: controller.load,
      ),
      NotifyLoadStatus.ready => null,
    };

    return Scaffold(
      appBar: AppBar(
        // The same wording as the row that opens this page, so the page and the
        // way to it read as one thing.
        title: Text(l10n.notifySettingsMenu),
        actions: [
          // Outside the status switch below on purpose. The settings on this
          // page need a push token; hearing whether this phone rings at all
          // does not — and a device with no token is precisely the one whose
          // owner wants to check.
          IconButton(
            tooltip: l10n.notifyTestTitle,
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => context.pushNamed(AppRoutes.notifyTest),
          ),
        ],
      ),
      // The rows about this phone sit above the state view, not behind it.
      // Where the alerts are for and what volume they play on are known
      // without a push token; and a 401 is precisely the state in which their
      // pages are needed — the backend has never seen this token because no
      // position was ever registered for it, and the location grant behind the
      // 401 is one the user can only reach through the location row.
      body: unready == null
          ? _NotifyList(controller: controller)
          : Column(
              children: [
                const _LocationModeTile(),
                const Divider(
                  height: 1,
                  indent: AppSpacing.lg,
                  endIndent: AppSpacing.lg,
                ),
                const _ChannelVolumeEntry(),
                Expanded(child: unready),
              ],
            ),
    );
  }
}

/// Where the alerts are for — the GPS or a township set by hand — linking to
/// the page that changes it. A township set by hand reads in the error tone:
/// every channel below then follows it, not where the user is.
class _LocationModeTile extends StatelessWidget {
  const _LocationModeTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final manual = context.watch<LocationMode>().manualTown;
    return ListTile(
      leading: manual == null
          ? const Icon(Icons.gps_fixed)
          : Icon(Icons.edit_location_alt_outlined, color: colors.error),
      title: Text(l10n.locationModeTitle),
      subtitle: manual == null
          ? Text(l10n.locationModeAuto)
          : Text(
              l10n.locationModeManualSummary(manual.fullName),
              style: TextStyle(color: colors.error),
            ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.pushNamed(AppRoutes.locationMode),
    );
  }
}

/// The early warning's live presentation — Live Activities (iOS 18+), the
/// Live Update (Android 16+) — and the way to its system switch, either way.
///
/// There is no switch here, by design: the system's is the one that decides,
/// and the one the backend is told about, so this row says where it stands
/// and takes the user there. [PermissionHealth] reads it again on every
/// return, so the row has changed by the time they are back. Hidden where
/// neither applies.
class _LivePresentationTile extends StatelessWidget {
  const _LivePresentationTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = context.select<PermissionHealth, bool?>(
      (health) => health.liveActivitiesAllowed,
    );
    final presentation = context.select<PermissionHealth, LivePresentation?>(
      (health) => health.livePresentation,
    );
    if (enabled == null) return const SizedBox.shrink();
    return ListTile(
      leading: Icon(
        presentation == LivePresentation.liveUpdate
            ? Icons.timer_outlined
            : Icons.screen_lock_portrait_outlined,
      ),
      title: Text(livePresentationName(l10n, presentation)),
      subtitle: Text(
        enabled
            ? l10n.notifyLivePresentationOn
            : l10n.notifyLivePresentationOff,
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: () {
        final health = context.read<PermissionHealth>();
        final prompt = livePresentationPrompt(
          l10n,
          presentation,
          turnOff: enabled,
        );
        promptForSystemSettings(
          context,
          what: prompt.what,
          title: prompt.title,
          message: prompt.message,
          guide: prompt.guide,
          openSettings: health.openLiveActivitySettings,
        );
      },
    );
  }
}

/// The preset picker, then the grouped list of channels, one section per
/// domain.
class _NotifyList extends StatelessWidget {
  const _NotifyList({required this.controller});

  final NotifyController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sections = <({String title, List<NotifyChannel> channels})>[
      (title: l10n.notifySectionEew, channels: const [NotifyChannel.eew]),
      (
        title: l10n.notifySectionEarthquake,
        channels: const [
          NotifyChannel.monitor,
          NotifyChannel.report,
          NotifyChannel.intensity,
        ],
      ),
      (
        title: l10n.notifySectionWeather,
        channels: const [
          NotifyChannel.thunderstorm,
          NotifyChannel.weatherAdvisory,
          NotifyChannel.evacuation,
        ],
      ),
      (
        title: l10n.notifySectionTsunami,
        channels: const [NotifyChannel.tsunami],
      ),
      (
        title: l10n.notifySectionOther,
        channels: const [NotifyChannel.announcement],
      ),
    ];

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        // Where the alerts are for, ahead of which alerts: a township set by
        // hand changes what every channel below means.
        const _LocationModeTile(),
        const Divider(
          height: 1,
          indent: AppSpacing.lg,
          endIndent: AppSpacing.lg,
        ),
        // Channels an older version left on another volume: about the
        // channels below, so just above them, and only when there are any.
        const _ChannelVolumeEntry(),
        SectionHeader(l10n.notifyPresetSection),
        _PresetSection(controller: controller),
        for (final section in sections) ...[
          // Between categories — the preset picker above counts as one.
          const Divider(
            height: 1,
            indent: AppSpacing.lg,
            endIndent: AppSpacing.lg,
          ),
          SectionHeader(section.title),
          for (final channel in section.channels)
            _ChannelTile(controller: controller, channel: channel),
          // How an early warning is shown, beside which ones are sent.
          if (section.channels.contains(NotifyChannel.eew))
            const _LivePresentationTile(),
        ],
      ],
    );
  }
}

/// The entry for alert channels that play on another volume than this version
/// gives them; nothing at all when every channel matches, and always nothing
/// on iOS.
///
/// Android freezes a channel's sound when it is created, so an install whose
/// channels an older version made keeps that version's volumes through every
/// update — reports and monitors on the alarm volume, or the major alerts on
/// the notification volume — and the app cannot change them. Only clearing
/// DPIP's storage or reinstalling it does, and both erase every setting. That
/// trade is the user's to make, so this only says what is going on and how:
/// a row on the page they came to, with the details one tap away. No dialog,
/// no launch prompt.
class _ChannelVolumeEntry extends StatelessWidget {
  const _ChannelVolumeEntry();

  @override
  Widget build(BuildContext context) {
    final mismatches = context.watch<List<ChannelUsageMismatch>>();
    if (mismatches.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.volume_up_outlined),
          title: Text(l10n.notifyVolumeMismatchTitle),
          subtitle: Text(l10n.notifyVolumeMismatchSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (_) => _ChannelVolumeSheet(mismatches: mismatches),
          ),
        ),
        const Divider(
          height: 1,
          indent: AppSpacing.lg,
          endIndent: AppSpacing.lg,
        ),
      ],
    );
  }
}

/// Which channels, why the app cannot fix them, and how the user can — with
/// the cost said before the button, not after.
///
/// Channels are named as Android names them, which is what the user will see
/// under DPIP in the system settings.
class _ChannelVolumeSheet extends StatelessWidget {
  const _ChannelVolumeSheet({required this.mismatches});

  final List<ChannelUsageMismatch> mismatches;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    String volume(ChannelAudioUsage usage) => switch (usage) {
      ChannelAudioUsage.alarm => l10n.notifyVolumeAlarm,
      ChannelAudioUsage.notification => l10n.notifyVolumeNotification,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.notifyVolumeMismatchTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(l10n.notifyVolumeMismatchCause),
            const SizedBox(height: AppSpacing.sm),
            for (final mismatch in mismatches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(switch (mismatch.actual) {
                  ChannelAudioUsage.alarm => Icons.alarm_outlined,
                  ChannelAudioUsage.notification =>
                    Icons.notifications_outlined,
                }),
                title: Text(mismatch.name),
                subtitle: Text(
                  l10n.notifyVolumeMismatchChannel(
                    volume(mismatch.actual),
                    volume(mismatch.expected),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.notifyVolumeMismatchFix),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.notifyVolumeMismatchWarning,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.notifyVolumeMismatchOptional,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonalIcon(
              onPressed: openAppSettingsPage,
              icon: const Icon(Icons.settings_outlined),
              label: Text(l10n.notifyVolumeMismatchOpenAppInfo),
            ),
          ],
        ),
      ),
    );
  }
}

/// The presets as one radio group: the preset the settings currently are is
/// checked — 自訂 when they are none of them — and choosing another applies it
/// through [NotifyController.applyPreset].
///
/// While one is being applied it is the checked one, with a spinner in place
/// of its icon, and the rows below fill in as the server accepts each channel;
/// if it fails part-way, the check falls back to whatever the server ended up
/// holding (usually 自訂) and the same snackbar as a failed channel save says
/// so. Choosing it again resumes.
///
/// 自訂 is a state, not an action — there is nothing to apply — so it is only
/// enabled while it is the checked one; otherwise a screen reader would offer
/// a radio button that does nothing. It is reached by changing a channel.
class _PresetSection extends StatelessWidget {
  const _PresetSection({required this.controller});

  final NotifyController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final checked = controller.applying ?? controller.preset;

    return RadioGroup<NotifyPreset>(
      groupValue: checked,
      onChanged: (preset) {
        if (preset != null && preset != checked) _choose(context, preset);
      },
      child: Column(
        children: [
          for (final preset in NotifyPreset.values)
            RadioListTile<NotifyPreset>(
              value: preset,
              enabled:
                  !controller.busy &&
                  (preset != NotifyPreset.custom || checked == preset),
              controlAffinity: ListTileControlAffinity.trailing,
              secondary: controller.applying == preset
                  ? Semantics(
                      label: l10n.notifyPresetApplying,
                      child: const InlineLoading(),
                    )
                  : Icon(notifyPresetIcon(preset)),
              title: Text(notifyPresetLabel(preset, l10n)),
              subtitle: Text(notifyPresetDescription(preset, l10n)),
            ),
        ],
      ),
    );
  }

  /// Applies [preset] — after a confirmation when it would replace a
  /// hand-tuned combination, since that one cannot be brought back by tapping
  /// another preset.
  Future<void> _choose(BuildContext context, NotifyPreset preset) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (controller.preset == NotifyPreset.custom) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            l10n.notifyPresetConfirmTitle(notifyPresetLabel(preset, l10n)),
          ),
          content: Text(l10n.notifyPresetConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.notifyPresetApply),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final ok = await controller.applyPreset(preset);
    if (!ok && context.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.notifySetFailed)));
    }
  }
}

/// One channel row — its title, current selection, the volume its alerts
/// play on (Android), and (while a save is in flight) a spinner. Tapping opens
/// the option sheet.
class _ChannelTile extends StatelessWidget {
  const _ChannelTile({required this.controller, required this.channel});

  final NotifyController controller;
  final NotifyChannel channel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = controller.settings!;
    final saving = controller.saving == channel;
    // Locked during a preset too: its writes share this token's rate limit,
    // and a row changed mid-preset would be overwritten a moment later.
    final busy = controller.busy;
    final volumes = context.watch<AlertVolumes>();
    final option = notifyOptionLabel(settings.kindOf(channel), l10n);

    return ListTile(
      leading: Icon(notifyChannelIcon(channel)),
      title: Text(notifyChannelTitle(channel, l10n)),
      subtitle: Text(
        volumes.applies
            ? l10n.notifyOptionWithVolume(
                option,
                notifyVolumeLabel(
                  _VolumeChoice.of(volumes, channel).current,
                  l10n,
                ),
              )
            : option,
      ),
      trailing: saving
          ? const InlineLoading(size: 20)
          : const Icon(Icons.chevron_right),
      enabled: !busy,
      onTap: () => _edit(context),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final current = controller.settings!.optionOf(channel);
    final volumes = context.read<AlertVolumes>();

    final picked = await showModalBottomSheet<_Pick>(
      context: context,
      showDragHandle: true,
      builder: (_) => _OptionSheet(
        channel: channel,
        current: current,
        volume: volumes.applies ? _VolumeChoice.of(volumes, channel) : null,
      ),
    );
    final int chosen;
    switch (picked) {
      case null:
        return;
      case _VolumePick(:final usage):
        // On this phone only: nothing to send, nothing that can fail visibly.
        await volumes.choose(notifyVolumeCategory(channel), usage);
        return;
      case _OptionPick(:final index):
        chosen = index;
    }

    final ok = await controller.setChannel(channel, chosen);
    if (!ok && context.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.notifySetFailed)));
    }
  }
}

/// What the option sheet pops: a filter option for the server, or a volume
/// for this phone.
sealed class _Pick {
  const _Pick();
}

final class _OptionPick extends _Pick {
  const _OptionPick(this.index);

  /// The option's wire index.
  final int index;
}

final class _VolumePick extends _Pick {
  const _VolumePick(this.usage);

  /// Null: the category's default, where its alerts differ.
  final ChannelAudioUsage? usage;
}

/// A row's volume choice as the sheet shows it.
///
/// A category whose alerts all play on one volume offers the two volumes,
/// that one marked as the default. A category whose major alert is on the
/// alarm volume and the rest are not offers that split as a third choice,
/// and it is the default: choosing either volume moves all of its alerts.
class _VolumeChoice {
  const _VolumeChoice({
    required this.options,
    required this.fallback,
    required this.current,
  });

  factory _VolumeChoice.of(AlertVolumes volumes, NotifyChannel channel) {
    final category = notifyVolumeCategory(channel);
    final fallback = AlertVolumes.defaultOf(category);
    return _VolumeChoice(
      options: [
        if (fallback == null) null,
        ChannelAudioUsage.alarm,
        ChannelAudioUsage.notification,
      ],
      fallback: fallback,
      current: volumes.choiceOf(category) ?? fallback,
    );
  }

  final List<ChannelAudioUsage?> options;

  /// The choice the category starts on.
  final ChannelAudioUsage? fallback;

  final ChannelAudioUsage? current;
}

/// The bottom sheet listing a channel's options; tapping one pops its wire
/// index (mirroring the selection style used elsewhere: a leading icon +
/// title with a trailing check on the active row — see
/// `DefaultMapLayerPage`). The **only** colour in the list is that trailing
/// check — every icon stays neutral, so the selection stays the one thing
/// your eye is drawn to.
///
/// [optionsFor] is wire order (its index *is* the value sent to the server,
/// so that order can't change), broadest-first from the user's point of view
/// — "off" sits at index 0 for every channel that has it. Every hand-built
/// list in this app reads top-to-bottom as "receive the most → receive
/// nothing", so display order is wire order **reversed**; each row keeps its
/// own original index for the check mark and the popped value.
///
/// Hierarchy comes from structure, not colour: a channel that has an "off"
/// option gets a divider right above it and its row dimmed, so the list reads
/// as two tiers — degrees of "on", then a clearly separate "off" — instead of
/// options flattened together with no sense of which is more.
///
/// The title is a plain left-aligned, bold, large heading — no icon, no
/// [ListTile] shape — so it can't be mistaken for another tappable row
/// (mirrors `ReportFilterSheet`'s own sheet title). It's tinted
/// [ColorScheme.primary], the same role [SectionHeader] uses for this page's
/// own category labels, so the sheet's title reads as the same kind of
/// heading rather than a differently-styled one-off.
///
/// On Android a second group follows: the volume the channel's alerts play
/// on, with one line on what the difference is. Tapping a volume pops it
/// instead of an option; it is this phone's, so it applies at once.
class _OptionSheet extends StatelessWidget {
  const _OptionSheet({
    required this.channel,
    required this.current,
    this.volume,
  });

  final NotifyChannel channel;
  final int current;

  /// The volume choice; null where there is none to make (off Android).
  final _VolumeChoice? volume;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final options = notifyOptionsForDisplay(channel);
    final volume = this.volume;
    final check = Icon(Icons.check, color: theme.colorScheme.primary);

    return SafeArea(
      // The volume group makes this taller than a sheet's default height on a
      // small phone.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                notifyChannelTitle(channel, l10n),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            for (final (wireIndex, kind) in options) ...[
              if (kind == NotifyOptionKind.off)
                const Divider(
                  height: 1,
                  indent: AppSpacing.lg,
                  endIndent: AppSpacing.lg,
                ),
              ListTile(
                iconColor: kind == NotifyOptionKind.off
                    ? theme.colorScheme.onSurfaceVariant
                    : null,
                textColor: kind == NotifyOptionKind.off
                    ? theme.colorScheme.onSurfaceVariant
                    : null,
                leading: Icon(notifyOptionIcon(kind)),
                title: Text(notifyOptionLabel(kind, l10n)),
                trailing: wireIndex == current ? check : null,
                onTap: () => Navigator.pop(context, _OptionPick(wireIndex)),
              ),
            ],
            if (volume != null) ...[
              const Divider(
                height: 1,
                indent: AppSpacing.lg,
                endIndent: AppSpacing.lg,
              ),
              SectionHeader(l10n.notifyVolumeSection),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  l10n.notifyVolumeExplain,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final usage in volume.options)
                ListTile(
                  leading: Icon(notifyVolumeIcon(usage)),
                  title: Text(
                    usage == volume.fallback
                        ? l10n.notifyVolumeChoiceDefault(
                            notifyVolumeLabel(usage, l10n),
                          )
                        : notifyVolumeLabel(usage, l10n),
                  ),
                  subtitle: usage == null
                      ? Text(l10n.notifyVolumeChoiceByLevelDetail)
                      : null,
                  trailing: usage == volume.current ? check : null,
                  onTap: () => Navigator.pop(context, _VolumePick(usage)),
                ),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}
