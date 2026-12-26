import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/core/meshtastic/mesh_node_store.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_readouts.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_toast.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One message. Received messages sit left with their sender; sent ones sit
/// right in the primary tint.
class MeshMessageBubble extends StatelessWidget {
  const MeshMessageBubble({
    super.key,
    required this.message,
    required this.controller,
  });

  final MeshChatMessage message;
  final MeshChatController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final outgoing = message.outgoing;
    final empty = message.text.isEmpty;
    final background = outgoing
        ? colors.primaryContainer
        : colors.surfaceContainerHigh;
    final foreground = outgoing ? colors.onPrimaryContainer : colors.onSurface;
    final muted = foreground.withValues(alpha: 0.7);
    // Selected per sender: a node-info packet naming this sender updates the
    // label, and every other packet leaves this bubble untouched.
    final senderName = outgoing
        ? null
        : context.select<MeshNodeStore, String?>(
            (s) => s.byNum(message.from)?.displayName,
          );
    // Name and id together: names collide on a mesh (several radios ship with
    // the same default), and the id is what tells two 「Meshtastic」 apart.
    // With no name yet, the id alone is the whole label.
    final senderId = '0x${message.from.toRadixString(16)}';
    final senderLabel = (senderName == null || senderName.isEmpty)
        ? senderId
        : '$senderName($senderId)';

    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Material(
            color: background,
            borderRadius: AppRadius.medium,
            child: InkWell(
              borderRadius: AppRadius.medium,
              onLongPress: empty
                  ? null
                  : () async {
                      await Clipboard.setData(
                        ClipboardData(text: message.text),
                      );
                      if (context.mounted) {
                        meshToast(context, l10n.meshtasticCopied);
                      }
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!outgoing)
                      Text(
                        senderLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    // A hex dump is text too, so without this label the bubble
                    // would be claiming somebody typed "48 65 6c 6c 6f".
                    if (message.binary)
                      Text(
                        l10n.meshtasticBinaryPayload(
                          meshBytesLabel(MeshPayload.hexBytes(message.text)),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    Text(
                      empty ? l10n.meshtasticEmptyMessage : message.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: empty ? muted : foreground,
                        fontStyle: empty ? FontStyle.italic : null,
                        // Monospace so the pairs column up and a wrapped dump
                        // still reads as bytes rather than as prose.
                        //
                        // 'monospace' is a generic family Skia resolves through
                        // Android's font manager; CoreText has never heard of
                        // it, so on iOS it silently falls back to the
                        // proportional default and the columns stop lining up.
                        // The fallbacks are what make the comment above true on
                        // both platforms.
                        fontFamily: message.binary ? 'monospace' : null,
                        fontFamilyFallback: message.binary
                            ? const ['Menlo', 'Courier']
                            : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay.fromDateTime(message.timestamp),
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
