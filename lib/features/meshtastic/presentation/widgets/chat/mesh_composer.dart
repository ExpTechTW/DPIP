import 'dart:async';
import 'dart:convert';

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/meshtastic/domain/mesh_packet.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/mesh_toast.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The pinned composer. Disabled until the radio is connected *and* configured
/// — sending earlier is rejected by the transport anyway.
class MeshComposer extends StatefulWidget {
  const MeshComposer({
    super.key,
    required this.controller,
    required this.channel,
  });

  final MeshChatController controller;

  /// The channel a message goes out on — whatever tab is open.
  final int channel;

  @override
  State<MeshComposer> createState() => _MeshComposerState();
}

class _MeshComposerState extends State<MeshComposer> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final failure = await widget.controller.send(text, channel: widget.channel);
    if (!mounted) return;
    setState(() => _sending = false);
    if (failure != null) {
      meshToast(context, failure);
      return;
    }
    _text.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final enabled = widget.controller.isConnected && !_sending;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _text,
                    focusNode: _focus,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    // Byte-based, not character-based: the frame budget is in
                    // UTF-8 bytes, and `maxLength` counts characters — it
                    // would promise a CJK writer three times the room there is.
                    inputFormatters: composerInputFormatters,
                    onSubmitted: (_) => unawaited(_send()),
                    decoration: InputDecoration(
                      hintText: l10n.meshtasticSendHint,
                      filled: true,
                      isDense: true,
                      border: const OutlineInputBorder(
                        borderRadius: AppRadius.large,
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _text,
                    builder: (context, value, _) => _QuotaBar(text: value.text),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            // Rebuilds with the field so the button lights up only once
            // there's something to send.
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _text,
              builder: (context, value, _) => IconButton.filled(
                tooltip: l10n.meshtasticSend,
                onPressed: enabled && value.text.trim().isNotEmpty
                    ? () => unawaited(_send())
                    : null,
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the composer feeds its `TextField`. Public so the cap can be tested
/// against a real field rather than by reaching into a private class.
const List<TextInputFormatter> composerInputFormatters = [
  _ByteLimitFormatter(MeshPorts.maxTextBytes),
];

/// Caps the field at [maxBytes] **UTF-8 bytes**.
///
/// A mesh frame's budget is bytes, and the alphabet decides the exchange rate:
/// one Latin letter costs 1, one Chinese character costs 3. Flutter's
/// `maxLength` counts characters, so it would let a Chinese message grow to
/// roughly three times what can actually be transmitted, and the send would
/// then fail at the radio with a message the user can't act on.
///
/// Over-long input is truncated rather than rejected, so pasting a long text
/// keeps as much as fits instead of dropping all of it — cut on grapheme
/// clusters so an emoji or a combining mark is never split in half.
class _ByteLimitFormatter extends TextInputFormatter {
  const _ByteLimitFormatter(this.maxBytes);

  final int maxBytes;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_utf8Length(newValue.text) <= maxBytes) return newValue;
    final buffer = StringBuffer();
    var used = 0;
    for (final cluster in newValue.text.characters) {
      final cost = _utf8Length(cluster);
      if (used + cost > maxBytes) break;
      buffer.write(cluster);
      used += cost;
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

int _utf8Length(String text) => utf8.encode(text).length;

/// How much of one mesh frame the draft already occupies.
///
/// Shown as a bar rather than a number alone because the limit is in bytes:
/// "148/221" means little on its own, but a bar that is two-thirds full is
/// immediately readable.
class _QuotaBar extends StatelessWidget {
  const _QuotaBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox(height: AppSpacing.sm);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final used = _utf8Length(text);
    final ratio = (used / MeshPorts.maxTextBytes).clamp(0.0, 1.0);
    final full = used >= MeshPorts.maxTextBytes;
    final color = full
        ? colors.error
        : ratio > 0.8
        ? colors.tertiary
        : colors.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 3,
                backgroundColor: colors.surfaceContainerHighest,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // l10n-ignore: byte budget readout
          Text(
            '$used/${MeshPorts.maxTextBytes}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: full ? colors.error : colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
