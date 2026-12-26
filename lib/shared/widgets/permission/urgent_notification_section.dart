/// The Android notification channels that may break through Do Not Disturb.
library;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/notifications/channels/urgent_notification_settings.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/permission/permission_row.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [channel] still deserves the "came back unchanged" hint.
///
/// The user went to that channel's settings to let it through Do Not Disturb;
/// finding the switch still off says the trip did not take. Like every other
/// row's feedback, it stands until the thing it asks for is done, and only on
/// the channel that was opened — the rest were never asked about.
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
class UrgentNotificationSection extends StatelessWidget {
  const UrgentNotificationSection({
    super.key,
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
  /// [PermissionItem], so a section-wide flag would spin all of them.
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
