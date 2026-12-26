/// Localized titles, icons, and option labels for the notification channels
/// and presets — the presentation-only mapping the settings page and its
/// sheets share.
library;

import 'package:dpip/core/notifications/channels/alert_volume_category.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/features/notification/domain/notify_preset.dart';
import 'package:dpip/features/notification/domain/notify_settings.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The channel's display title.
String notifyChannelTitle(NotifyChannel channel, AppLocalizations l10n) =>
    switch (channel) {
      NotifyChannel.eew => l10n.notifyEew,
      NotifyChannel.monitor => l10n.notifyMonitor,
      NotifyChannel.report => l10n.notifyReport,
      NotifyChannel.intensity => l10n.notifyIntensity,
      NotifyChannel.thunderstorm => l10n.notifyThunderstorm,
      NotifyChannel.weatherAdvisory => l10n.notifyAdvisory,
      NotifyChannel.evacuation => l10n.notifyEvacuation,
      NotifyChannel.tsunami => l10n.notifyTsunami,
      NotifyChannel.announcement => l10n.notifyAnnouncement,
    };

/// The channel's leading icon (outlined, per the icon convention) — one fixed
/// icon regardless of the current option; the subtitle carries the state.
IconData notifyChannelIcon(NotifyChannel channel) => switch (channel) {
  NotifyChannel.eew => Icons.crisis_alert_outlined,
  NotifyChannel.monitor => Icons.monitor_heart_outlined,
  NotifyChannel.report => Icons.description_outlined,
  NotifyChannel.intensity => Icons.summarize_outlined,
  NotifyChannel.thunderstorm => Icons.thunderstorm_outlined,
  NotifyChannel.weatherAdvisory => Icons.warning_amber_outlined,
  NotifyChannel.evacuation => Icons.directions_run_outlined,
  NotifyChannel.tsunami => Icons.tsunami_outlined,
  NotifyChannel.announcement => Icons.campaign_outlined,
};

/// The volume category behind [channel]'s row. Every row has one: each of
/// these categories carries an alert with a sound.
AlertVolumeCategory notifyVolumeCategory(NotifyChannel channel) =>
    switch (channel) {
      NotifyChannel.eew => AlertVolumeCategory.eew,
      NotifyChannel.monitor => AlertVolumeCategory.monitor,
      NotifyChannel.report => AlertVolumeCategory.report,
      NotifyChannel.intensity => AlertVolumeCategory.intensity,
      NotifyChannel.thunderstorm => AlertVolumeCategory.thunderstorm,
      NotifyChannel.weatherAdvisory => AlertVolumeCategory.weatherAdvisory,
      NotifyChannel.evacuation => AlertVolumeCategory.evacuation,
      NotifyChannel.tsunami => AlertVolumeCategory.tsunami,
      NotifyChannel.announcement => AlertVolumeCategory.announcement,
    };

/// The label of a volume choice. Null is the default of a category whose
/// alerts differ — the major one on the alarm volume, the rest not.
String notifyVolumeLabel(ChannelAudioUsage? usage, AppLocalizations l10n) =>
    switch (usage) {
      ChannelAudioUsage.alarm => l10n.notifyVolumeChoiceAlarm,
      ChannelAudioUsage.notification => l10n.notifyVolumeChoiceNotification,
      null => l10n.notifyVolumeChoiceByLevel,
    };

/// A volume choice's leading icon.
IconData notifyVolumeIcon(ChannelAudioUsage? usage) => switch (usage) {
  ChannelAudioUsage.alarm => Icons.alarm_outlined,
  ChannelAudioUsage.notification => Icons.notifications_outlined,
  null => Icons.tune_outlined,
};

/// The label for one option kind.
String notifyOptionLabel(NotifyOptionKind kind, AppLocalizations l10n) =>
    switch (kind) {
      NotifyOptionKind.off => l10n.notifyOptOff,
      NotifyOptionKind.all => l10n.notifyOptAll,
      NotifyOptionKind.localIntensity4 => l10n.notifyOptLocalIntensity4,
      NotifyOptionKind.localIntensity1 => l10n.notifyOptLocalIntensity1,
      NotifyOptionKind.weatherLocal => l10n.notifyOptWeatherLocal,
      NotifyOptionKind.tsunamiWarning => l10n.notifyOptTsunamiWarning,
      NotifyOptionKind.tsunamiAll => l10n.notifyOptTsunamiAll,
    };

/// The option's leading icon in the picker sheet — a coarse "how much" cue
/// (silenced, narrow threshold, or everything) shared by every channel's
/// option list, per DESIGN.md's "every menu row has a leading icon" rule.
IconData notifyOptionIcon(NotifyOptionKind kind) => switch (kind) {
  NotifyOptionKind.off => Icons.notifications_off_outlined,
  NotifyOptionKind.all => Icons.notifications_active_outlined,
  NotifyOptionKind.localIntensity4 => Icons.notification_important_outlined,
  NotifyOptionKind.localIntensity1 => Icons.notifications_outlined,
  NotifyOptionKind.weatherLocal => Icons.notifications_outlined,
  NotifyOptionKind.tsunamiWarning => Icons.notification_important_outlined,
  NotifyOptionKind.tsunamiAll => Icons.notifications_active_outlined,
};

/// The preset's display name.
String notifyPresetLabel(NotifyPreset preset, AppLocalizations l10n) =>
    switch (preset) {
      NotifyPreset.recommended => l10n.notifyPresetRecommended,
      NotifyPreset.all => l10n.notifyPresetAll,
      NotifyPreset.emergencyOnly => l10n.notifyPresetEmergencyOnly,
      NotifyPreset.custom => l10n.notifyPresetCustom,
    };

/// One sentence on what the preset turns on — and, where it matters, off.
String notifyPresetDescription(NotifyPreset preset, AppLocalizations l10n) =>
    switch (preset) {
      NotifyPreset.recommended => l10n.notifyPresetRecommendedDescription,
      NotifyPreset.all => l10n.notifyPresetAllDescription,
      NotifyPreset.emergencyOnly => l10n.notifyPresetEmergencyOnlyDescription,
      NotifyPreset.custom => l10n.notifyPresetCustomDescription,
    };

/// The preset's leading icon — the same "how much" cue as
/// [notifyOptionIcon], so "everything" and "only the urgent" read alike in
/// both pickers.
IconData notifyPresetIcon(NotifyPreset preset) => switch (preset) {
  NotifyPreset.recommended => Icons.recommend_outlined,
  NotifyPreset.all => Icons.notifications_active_outlined,
  NotifyPreset.emergencyOnly => Icons.notification_important_outlined,
  NotifyPreset.custom => Icons.edit_notifications_outlined,
};
