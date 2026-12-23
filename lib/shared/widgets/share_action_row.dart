import 'dart:math' as math;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/settings/display_settings.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum ShareAction { copy, share, save, instagramStories }

/// Resolves the button's current global bounds, or null if it has gone away.
typedef ShareOrigin = Rect? Function();

/// A single row even when the selected image has only one destination.
class ShareActionRow extends StatefulWidget {
  const ShareActionRow({
    super.key,
    required this.offerInstagram,
    required this.onAction,
    this.busy,
  });

  final bool offerInstagram;
  // System sharing may need to stage a file before presenting the popover.
  // Measure again at presentation time instead of keeping a stale rectangle.
  final void Function(ShareAction action, ShareOrigin? shareOrigin)? onAction;
  final ShareAction? busy;

  @override
  State<ShareActionRow> createState() => _ShareActionRowState();
}

class _ShareActionRowState extends State<ShareActionRow> {
  static const _height = 56.0;
  final _focus = FocusNode();
  final _menu = MenuController();
  int _opening = 0;
  bool _sentThisFrame = false;
  double _maxHeight = double.infinity;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Rect? _anchor() {
    if (!mounted) return null;
    final trigger = _focus.context;
    if (trigger == null || !trigger.mounted) return null;
    final box = trigger.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    if (!rect.isFinite || rect.isEmpty || !rect.overlaps(screen)) return null;
    return rect;
  }

  void _toggle(MediaQueryData viewport, Rect anchor) {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    final safe = viewport.padding.deflateRect(
      viewport.viewInsets.deflateRect(Offset.zero & viewport.size),
    );
    // MenuAnchor flips above the button near the bottom edge. Limit the
    // scrollable panel to the larger side so it never covers its own trigger.
    setState(() {
      _opening++;
      _maxHeight = math.max(
        0,
        math.max(anchor.top - safe.top, safe.bottom - anchor.bottom) -
            AppSpacing.sm,
      );
    });
    _menu.open();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = widget.busy;
    final send = busy == null ? widget.onAction : null;
    final route = ModalRoute.of(context);
    bool canSend() =>
        mounted &&
        route?.isCurrent == true &&
        widget.busy == null &&
        widget.onAction != null;
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    final sharing =
        busy == ShareAction.share || busy == ShareAction.instagramStories;
    Widget icon(IconData data, bool pending) => SizedBox.square(
      dimension: AppSpacing.xl,
      child: !pending
          ? Icon(data)
          : reduced
          ? const Icon(Icons.hourglass_empty_rounded)
          : const CircularProgressIndicator(strokeWidth: 2),
    );
    Widget utility(ShareAction action, IconData data, String label) => Tooltip(
      message: label,
      // Keep hover help without stealing a sustained press from the button.
      triggerMode: TooltipTriggerMode.manual,
      excludeFromSemantics: true,
      child: IconButton.filledTonal(
        style: IconButton.styleFrom(
          animationDuration: Duration.zero,
          fixedSize: const Size.square(_height),
          visualDensity: VisualDensity.standard,
          shape: const CircleBorder(),
        ),
        onPressed: send == null ? null : () => send(action, null),
        icon: Semantics(
          label: label,
          value: busy == action ? l10n.reportShareExporting : null,
          child: icon(data, busy == action),
        ),
      ),
    );

    // SafeArea has consumed the sheet's insets, but the overlay still needs them.
    final viewport = MediaQuery.of(Overlay.of(context).context);
    Widget primary() => FilledButton(
      focusNode: _focus,
      onPressed: send == null
          ? null
          : () {
              if (!canSend() || _sentThisFrame) return;
              final anchor = _anchor();
              if (anchor == null) return;
              if (widget.offerInstagram) {
                _toggle(viewport, anchor);
              } else {
                // A chooser can dismiss before the next frame rebuilds the
                // busy button. Consume only one direct activation per frame.
                _sentThisFrame = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _sentThisFrame = false;
                });
                widget.onAction?.call(ShareAction.share, _anchor);
              }
            },
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        elevation: 0,
        animationDuration: Duration.zero,
        minimumSize: const Size(kMinInteractiveDimension, _height),
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.all(AppSpacing.sm),
      ),
      child: Semantics(
        label: l10n.reportShareSend,
        value: sharing ? l10n.reportShareExporting : null,
        expanded: widget.offerInstagram && send != null ? _menu.isOpen : null,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            icon(Icons.share_rounded, sharing),
            Flexible(
              child: Text(l10n.reportShareSend, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );

    final highContrast =
        context.select<DisplaySettings?, bool>(
          (display) => display?.contrast == ContrastStep.high,
        ) ||
        MediaQuery.highContrastOf(context);
    final safeWidth =
        viewport.size.width -
        viewport.padding.horizontal -
        viewport.viewInsets.horizontal -
        2 * AppSpacing.sm;
    final fontSize = Theme.of(context).textTheme.labelLarge!.fontSize!;
    final enlarged =
        MediaQuery.textScalerOf(context).scale(fontSize) > fontSize;
    final width = math.min(enlarged ? 320.0 : 240.0, math.max(0.0, safeWidth));
    final opening = _opening;
    Widget item(ShareAction action, IconData data, String label) =>
        MenuItemButton(
          autofocus: action == ShareAction.instagramStories,
          semanticsLabel: action == ShareAction.instagramStories
              ? l10n.reportShareInstagramAccessibility
              : label,
          // The framework dispatches onPressed post-frame. Keep ownership
          // until then so a cancelled or replaced opening cannot dispatch.
          closeOnActivate: false,
          onPressed: send == null
              ? null
              : () {
                  if (!canSend() || opening != _opening || !_menu.isOpen) {
                    return;
                  }
                  _menu.close();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!canSend() ||
                        opening != _opening ||
                        !widget.offerInstagram ||
                        _menu.isOpen ||
                        MediaQuery.sizeOf(context) != viewport.size ||
                        _anchor() == null) {
                      return;
                    }
                    widget.onAction?.call(
                      action,
                      action == ShareAction.share ? _anchor : null,
                    );
                  });
                },
          style: MenuItemButton.styleFrom(
            minimumSize: const Size(0, kMinInteractiveDimension),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(data, size: 20),
              Expanded(child: Text(label)),
            ],
          ),
        );

    final menu = MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: viewport.padding,
        viewInsets: viewport.viewInsets,
        viewPadding: viewport.viewPadding,
      ),
      child: MenuAnchor(
        controller: _menu,
        childFocusNode: _focus,
        consumeOutsideTap: true,
        crossAxisUnconstrained: false,
        alignmentOffset: Offset(-width / 2, AppSpacing.xs),
        style: MenuStyle(
          alignment: AlignmentDirectional.bottomCenter,
          side: WidgetStatePropertyAll(
            highContrast
                ? BorderSide(color: Theme.of(context).colorScheme.outline)
                : BorderSide.none,
          ),
          minimumSize: WidgetStatePropertyAll(Size(width, 0)),
          maximumSize: WidgetStatePropertyAll(Size(width, _maxHeight)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: AppSpacing.xs),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.medium),
          ),
          visualDensity: VisualDensity.standard,
        ),
        menuChildren: [
          item(
            ShareAction.instagramStories,
            Icons.photo_camera_rounded,
            l10n.reportShareInstagram,
          ),
          item(
            ShareAction.share,
            Icons.more_horiz_rounded,
            l10n.reportShareOtherMethods,
          ),
        ],
        builder: (context, controller, _) => PopScope(
          canPop: !controller.isOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) controller.close();
          },
          child: primary(),
        ),
      ),
    );

    return Row(
      spacing: AppSpacing.md,
      children: [
        utility(
          ShareAction.copy,
          Icons.content_copy_rounded,
          l10n.reportShareCopy,
        ),
        Expanded(child: widget.offerInstagram ? menu : primary()),
        utility(ShareAction.save, Icons.download_rounded, l10n.reportShareSave),
      ],
    );
  }
}
