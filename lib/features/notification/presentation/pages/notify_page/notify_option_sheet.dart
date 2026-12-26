/// The sheet a channel's row opens: its filter options and, on Android, the
/// volume its alerts play on.
library;

import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/notifications/channels/alert_volumes.dart';
import 'package:dpip/core/notifications/channels/plain_channels.dart';
import 'package:dpip/features/notification/domain/notify_settings.dart';
import 'package:dpip/features/notification/presentation/notify_labels.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// What the option sheet pops: a filter option for the server, or a volume
/// for this phone.
sealed class NotifyPick {
  const NotifyPick();
}

/// A filter option was tapped.
final class NotifyOptionPick extends NotifyPick {
  const NotifyOptionPick(this.index);

  /// The option's wire index.
  final int index;
}

/// A volume was tapped.
final class NotifyVolumePick extends NotifyPick {
  const NotifyVolumePick(this.usage);

  /// Null: the category's default, where its alerts differ.
  final ChannelAudioUsage? usage;
}

/// A row's volume choice as the sheet shows it.
///
/// A category whose alerts all play on one volume offers the two volumes,
/// that one marked as the default. A category whose major alert is on the
/// alarm volume and the rest are not offers that split as a third choice,
/// and it is the default: choosing either volume moves all of its alerts.
class NotifyVolumeChoice {
  const NotifyVolumeChoice({
    required this.options,
    required this.fallback,
    required this.current,
  });

  factory NotifyVolumeChoice.of(AlertVolumes volumes, NotifyChannel channel) {
    final category = notifyVolumeCategory(channel);
    final fallback = AlertVolumes.defaultOf(category);
    return NotifyVolumeChoice(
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
class NotifyOptionSheet extends StatelessWidget {
  const NotifyOptionSheet({
    super.key,
    required this.channel,
    required this.current,
    this.volume,
  });

  final NotifyChannel channel;
  final int current;

  /// The volume choice; null where there is none to make (off Android).
  final NotifyVolumeChoice? volume;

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
                onTap: () =>
                    Navigator.pop(context, NotifyOptionPick(wireIndex)),
              ),
            ],
            if (volume != null)
              ..._volumeGroup(context, theme, l10n, volume, check),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }

  /// The volume the channel's alerts play on, with one line on what the
  /// difference is.
  List<Widget> _volumeGroup(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
    NotifyVolumeChoice volume,
    Widget check,
  ) => [
    const Divider(height: 1, indent: AppSpacing.lg, endIndent: AppSpacing.lg),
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
              ? l10n.notifyVolumeChoiceDefault(notifyVolumeLabel(usage, l10n))
              : notifyVolumeLabel(usage, l10n),
        ),
        subtitle: usage == null
            ? Text(l10n.notifyVolumeChoiceByLevelDetail)
            : null,
        trailing: usage == volume.current ? check : null,
        onTap: () => Navigator.pop(context, NotifyVolumePick(usage)),
      ),
  ];
}
