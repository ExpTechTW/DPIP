import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/mesh_radio.dart';
import 'package:material_ui/material_ui.dart';

/// Which channel is being read and written, as a dropdown.
///
/// A dropdown rather than a row of tabs because the channels are a list the
/// user picks *one* of, and most radios carry several: tabs would either wrap
/// or scroll sideways, hiding the very choice they exist to present. It also
/// keeps a permanent, readable answer to "which channel am I in" on screen.
class MeshChannelPicker extends StatelessWidget {
  const MeshChannelPicker({
    super.key,
    required this.channels,
    required this.selected,
    required this.dpipIndex,
    required this.unread,
    required this.radio,
    required this.onSelected,
  });

  /// Received-and-not-yet-read counts, per channel — the red pills.
  final Map<int, int> unread;

  final List<MeshChannel> channels;
  final int selected;

  /// Which slot DPIP occupies, matched by index rather than by name: a
  /// channel restored from the log has no name, and a radio is free to carry
  /// DPIP under any index.
  final int? dpipIndex;
  final MeshRadioInfo? radio;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // DPIP first: it is the channel this app is responsible for, the others
    // are the user's own and are simply passed through.
    final ordered = [...channels]
      ..sort((a, b) {
        final aDpip = a.index == dpipIndex;
        final bDpip = b.index == dpipIndex;
        if (aDpip != bDpip) return aDpip ? -1 : 1;
        return a.index.compareTo(b.index);
      });
    final current = ordered.firstWhere(
      (c) => c.index == selected,
      orElse: () => ordered.first,
    );

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: PopupMenuButton<int>(
          initialValue: selected,
          onSelected: onSelected,
          borderRadius: AppRadius.medium,
          itemBuilder: (_) => [
            for (final channel in ordered)
              CheckedPopupMenuItem(
                value: channel.index,
                checked: channel.index == selected,
                child: Row(
                  children: [
                    if (channel.index == dpipIndex) ...[
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Text(_channelLabel(channel, radio)),
                    // The number is the *unread* count — how many messages
                    // arrived since this conversation was last read. A total
                    // says nothing actionable; "3 new" is the reason to tap.
                    if ((unread[channel.index] ?? 0) > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: colors.error,
                          borderRadius: AppRadius.small,
                        ),
                        child: Text(
                          // l10n-ignore: unread count
                          '${unread[channel.index]}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onError,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  current.index == dpipIndex
                      ? Icons.shield_outlined
                      : Icons.tag,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  _channelLabel(current, radio),
                  style: theme.textTheme.titleSmall,
                ),
                Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                // Any *other* conversation with unread — the open one cannot
                // be unread, but its dot would sit next to its own name.
                if (unread.entries.any(
                  (entry) => entry.key != selected && entry.value > 0,
                )) ...[
                  const SizedBox(width: AppSpacing.xs),
                  _UnreadDot(color: colors.error),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The unread marker: a plain filled dot, sized to read at label scale.
class _UnreadDot extends StatelessWidget {
  const _UnreadDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

/// What to call a channel: its name, or for an unnamed primary the modem
/// preset the firmware names it after, or the slot number.
// l10n-ignore: channel index fallback
String _channelLabel(MeshChannel channel, MeshRadioInfo? radio) {
  if (channel.name.isNotEmpty) return channel.name;
  final preset = radio?.modemPreset;
  if (channel.index == 0 && preset != null && preset.isNotEmpty) return preset;
  return 'CH${channel.index}';
}
