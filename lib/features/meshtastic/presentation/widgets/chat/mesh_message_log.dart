import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/features/meshtastic/presentation/mesh_chat_controller.dart';
import 'package:dpip/features/meshtastic/presentation/widgets/chat/mesh_message_bubble.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/empty_view.dart';
import 'package:material_ui/material_ui.dart';

/// The message log, with a way back down.
///
/// Scrolling up through a long conversation strands the reader: new messages
/// keep landing at the bottom, the view stays where it was (correct — nothing
/// should yank the page out from under someone reading), and the only way back
/// is to fling. So a button appears once the bottom is off screen, exactly as
/// Discord does it, and disappears when it would do nothing.
class _ChatList extends StatefulWidget {
  const _ChatList({
    required this.messages,
    required this.controller,
    required this.firstUnread,
  });

  final List<MeshChatMessage> messages;
  final MeshChatController controller;
  final int firstUnread;

  @override
  State<_ChatList> createState() => _ChatListState();
}

class _ChatListState extends State<_ChatList> {
  final ScrollController _scroll = ScrollController();
  bool _canJump = false;

  /// How far from the newest message counts as "away from the bottom".
  ///
  /// Not zero: the list settles a pixel or two off the edge after a layout,
  /// and a button that flickers into view while the reader sits at the bottom
  /// is worse than no button.
  static const double _threshold = 240;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Reversed list: offset 0 *is* the newest message.
    final canJump = _scroll.hasClients && _scroll.offset > _threshold;
    if (canJump != _canJump) setState(() => _canJump = canJump);
  }

  void _jumpToLatest() {
    if (!_scroll.hasClients) return;
    // Animated rather than a jump: the reader needs to see that the *view*
    // moved to the bottom, not that the content changed under them.
    _scroll.animateTo(
      0,
      duration: AppMotion.medium,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          reverse: true,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          itemCount: widget.messages.length,
          itemBuilder: (context, index) {
            final message = widget.messages[index];
            // Reversed: the next index is the *older* message, so the day
            // label belongs to the oldest message of each day.
            final older = index + 1 < widget.messages.length
                ? widget.messages[index + 1]
                : null;
            final startsDay =
                older == null ||
                !DateUtils.isSameDay(older.timestamp, message.timestamp);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (startsDay) _DayLabel(date: message.timestamp),
                // The Discord line: everything below it arrived since the user
                // last read this conversation. Under the day label so a run
                // that starts a new day reads date-then-new, not new-then-date.
                if (index == widget.firstUnread) const _UnreadDivider(),
                MeshMessageBubble(
                  message: message,
                  controller: widget.controller,
                ),
              ],
            );
          },
        ),
        Positioned(
          right: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: AnimatedSlide(
            duration: AppMotion.fast,
            curve: Curves.easeOut,
            // Slides out downward rather than only fading: it comes from the
            // bottom edge, which is where it takes you.
            offset: _canJump ? Offset.zero : const Offset(0, 1.4),
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: _canJump ? 1 : 0,
              child: IgnorePointer(
                ignoring: !_canJump,
                child: FloatingActionButton.small(
                  onPressed: _jumpToLatest,
                  tooltip: l10n.meshtasticJumpToLatest,
                  child: const Icon(Icons.keyboard_double_arrow_down),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The Discord-style unread rule: a red line with a pill naming what it is,
/// sitting where the unseen messages begin.
class _UnreadDivider extends StatelessWidget {
  const _UnreadDivider();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: colors.error)),
          Container(
            margin: const EdgeInsets.only(left: AppSpacing.sm),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 1,
            ),
            decoration: BoxDecoration(
              color: colors.error,
              borderRadius: AppRadius.small,
            ),
            child: Text(
              l10n.meshtasticNewMessages,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.onError,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The message log — newest at the bottom, grouped by day.
class MeshMessageLog extends StatelessWidget {
  const MeshMessageLog({
    super.key,
    required this.controller,
    required this.channel,
  });

  final MeshChatController controller;

  /// Which channel to show. Always filtered, connected or not — channels are
  /// separate conversations, and interleaving them is wrong however little
  /// else is known about the radio.
  final int channel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final messages = [
      for (final message in controller.messages)
        if (message.channel == channel) message,
    ];
    if (messages.isEmpty) {
      return EmptyView(
        icon: controller.isConnected
            ? Icons.forum_outlined
            : Icons.bluetooth_disabled_outlined,
        message: controller.isConnected
            ? l10n.meshtasticNoMessages
            : l10n.meshtasticNotConnected,
      );
    }

    // Where the unread run begins: the oldest *received* message newer than
    // the read position the conversation was opened at. Newest-first, so the
    // last hit while walking forward is the oldest.
    final dividerTs = controller.unreadDividerTs(channel);
    var firstUnread = -1;
    if (dividerTs != null) {
      for (var i = 0; i < messages.length; i++) {
        final m = messages[i];
        if (m.outgoing) continue;
        if (m.timestamp.millisecondsSinceEpoch > dividerTs) {
          firstUnread = i;
        } else {
          break;
        }
      }
    }

    return _ChatList(
      messages: messages,
      controller: controller,
      firstUnread: firstUnread,
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: AppRadius.small,
          ),
          child: Text(
            MaterialLocalizations.of(context).formatMediumDate(date),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
