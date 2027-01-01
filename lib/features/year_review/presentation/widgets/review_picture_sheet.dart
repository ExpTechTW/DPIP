/// Choosing which picture of the year to share.
///
/// Every picture the year has data for is a page to swipe through, with a tab
/// each to jump to it and an arrow on either side to step. Nothing leaves the device until an action is tapped, and
/// it is always the picture in the middle that goes.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:dpip/app/theme/app_motion.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/image_clipboard.dart';
import 'package:dpip/core/platform/image_saver.dart';
import 'package:dpip/core/platform/instagram_stories.dart';
import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/image_save_feedback.dart';
import 'package:dpip/shared/widgets/share_action_row.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Shows the pictures of [review] and returns when the sheet has closed.
///
/// [renderer] stays the caller's to dispose.
Future<void> showReviewPictureSheet(
  BuildContext context, {
  required YearReview review,
  required ReviewPictureRenderer renderer,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 720),
  shape: const RoundedRectangleBorder(borderRadius: AppRadius.topSheet),
  clipBehavior: Clip.antiAlias,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.96,
    child: ReviewPictureSheet(review: review, renderer: renderer),
  ),
);

class ReviewPictureSheet extends StatefulWidget {
  const ReviewPictureSheet({
    super.key,
    required this.review,
    required this.renderer,
    this.saver,
    this.share,
  });

  final YearReview review;
  final ReviewPictureRenderer renderer;

  /// Test seams; production uses the platform's own.
  final ImageSaver? saver;
  final Future<ShareResult> Function(ShareParams)? share;

  @override
  State<ReviewPictureSheet> createState() => _ReviewPictureSheetState();
}

typedef _PictureKey = ({
  ReviewPictureCard card,
  ReviewPictureFormat format,
  ReviewPictureTheme theme,
});

class _ReviewPictureSheetState extends State<ReviewPictureSheet> {
  static const _minHeight = 560.0;

  /// Room for a picture's shadow, which its page would otherwise cut off.
  static const _previewInsets = EdgeInsets.fromLTRB(
    AppSpacing.xs,
    AppSpacing.xs,
    AppSpacing.xs,
    AppSpacing.lg,
  );

  late final List<ReviewPictureCard> _cards = reviewPictureCards(widget.review);
  late final ImageSaver _saver = widget.saver ?? createImageSaver();
  // Narrow enough that a phone shows the edges of the pictures on both sides.
  final _pages = PageController(viewportFraction: 0.72);
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// Finished pictures; null is one that could not be drawn.
  final _pictures = <_PictureKey, Uint8List?>{};
  final _drawing = <_PictureKey>{};

  /// The last picture shown per card, kept on screen while another format or
  /// theme of it is drawn.
  final _lastShown = <ReviewPictureCard, Uint8List>{};

  int _index = 0;
  ReviewPictureFormat _format = ReviewPictureFormat.story9By16;
  ReviewPictureTheme? _themeChoice;
  ShareAction? _busy;
  final _instagram = <InstagramStoriesMode, bool>{};

  ReviewPictureCard get _card => _cards[_index];

  ReviewPictureTheme get _theme =>
      _themeChoice ??
      (Theme.of(context).brightness == Brightness.dark
          ? ReviewPictureTheme.dark
          : ReviewPictureTheme.light);

  InstagramStoriesMode get _instagramMode => switch (_format) {
    ReviewPictureFormat.story9By16 => InstagramStoriesMode.background,
    ReviewPictureFormat.post4By5 => InstagramStoriesMode.sticker,
  };

  _PictureKey _keyOf(ReviewPictureCard card) =>
      (card: card, format: _format, theme: _theme);

  @override
  void initState() {
    super.initState();
    if (InstagramStories.isEnabled) unawaited(_findInstagram());
  }

  Future<void> _findInstagram() async {
    for (final mode in InstagramStoriesMode.values) {
      final availability = await InstagramStories.availability(mode);
      if (!mounted) return;
      setState(
        () => _instagram[mode] =
            availability != InstagramStoriesAvailability.unavailable,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drawAround();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Draws the chosen picture first, then the ones whose edges are visible.
  void _drawAround() {
    for (final index in [_index, _index + 1, _index - 1]) {
      if (index >= 0 && index < _cards.length) {
        unawaited(_draw(_keyOf(_cards[index])));
      }
    }
  }

  Future<void> _draw(_PictureKey key) async {
    if (_pictures.containsKey(key) || !_drawing.add(key)) return;
    final result = await widget.renderer.render(
      reviewPictureInput(widget.review, key.card),
      card: key.card,
      format: key.format,
      theme: key.theme,
    );
    if (!mounted) return;
    setState(() {
      _drawing.remove(key);
      final png = _pictures[key] = result.valueOrNull;
      if (png != null && key == _keyOf(key.card)) _lastShown[key.card] = png;
    });
  }

  void _retry(_PictureKey key) {
    setState(() => _pictures.remove(key));
    unawaited(_draw(key));
  }

  void _select(void Function() change) {
    if (_busy != null) return;
    _messenger.currentState?.hideCurrentSnackBar();
    setState(change);
    for (final card in _cards) {
      if (_pictures[_keyOf(card)] case final png?) _lastShown[card] = png;
    }
    _drawAround();
  }

  void _goTo(int index) {
    if (_busy != null || index == _index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      unawaited(
        _pages.animateToPage(
          index,
          duration: AppMotion.slow,
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _export(
    Uint8List png,
    ShareAction action,
    ShareOrigin? origin,
  ) async {
    if (_busy != null) return;
    final l10n = AppLocalizations.of(context);
    final dark = _theme == ReviewPictureTheme.dark;
    final mode = _instagramMode;
    final fileName =
        'dpip-year-review-${widget.review.year}-${_card.name}-'
        '${_format == ReviewPictureFormat.story9By16 ? '9x16' : '4x5'}.png';
    _messenger.currentState?.hideCurrentSnackBar();
    setState(() => _busy = action);
    String? message;
    var openSettings = false;
    try {
      switch (action) {
        case ShareAction.share:
          final result = await (widget.share ?? SharePlus.instance.share)(
            ShareParams(
              files: [XFile.fromData(png, mimeType: 'image/png')],
              fileNameOverrides: [fileName],
              text: l10n.yearReviewShareSubject(widget.review.year),
              sharePositionOrigin: origin?.call(),
            ),
          );
          if (result.status == ShareResultStatus.unavailable) {
            message = l10n.yearReviewShareFailed;
          }
        case ShareAction.save:
          final result = await _saver.saveToGalleryIfCurrent(
            bytes: png,
            fileName: fileName,
            isCurrent: () => mounted,
          );
          message = result?.when(
            ok: (_) => l10n.reportDetailImageSaved,
            err: (failure) {
              final reason = imageSaveFailureReason(failure);
              openSettings =
                  reason == ImageSaveFailureReason.permissionSettingsRequired;
              return reason.message(l10n);
            },
          );
        case ShareAction.copy:
          if (await copyPngToClipboard(png)) message = l10n.reportShareCopied;
        case ShareAction.instagramStories:
          final handoff = await InstagramStories.sharePng(
            png,
            mode: mode,
            dark: dark,
            isCurrent: () => mounted,
          );
          if (handoff == InstagramStoriesHandoff.unavailable) {
            _instagram[mode] = false;
          }
          message = switch (handoff) {
            null => null,
            InstagramStoriesHandoff.opened => l10n.reportShareInstagramOpened,
            InstagramStoriesHandoff.unavailable =>
              l10n.reportShareInstagramUnavailable,
            InstagramStoriesHandoff.failed =>
              l10n.reportShareInstagramLaunchFailed,
          };
      }
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'Exporting a year review picture failed');
      message = switch (action) {
        ShareAction.copy => l10n.reportShareCopyFailed,
        ShareAction.save => ImageSaveFailureReason.failed.message(l10n),
        ShareAction.share => l10n.yearReviewShareFailed,
        ShareAction.instagramStories => l10n.reportShareInstagramLaunchFailed,
      };
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (message == null) return;
    _messenger.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(message),
        action: openSettings
            ? SnackBarAction(
                label: l10n.permissionOpenSettings,
                onPressed: openAppSettingsPage,
              )
            : null,
      ),
    );
  }

  String _labelOf(AppLocalizations l10n, ReviewPictureCard card) =>
      switch (card) {
        ReviewPictureCard.summary => l10n.yearReviewPictureSummary,
        ReviewPictureCard.usage => l10n.yearReviewPictureUsage,
        ReviewPictureCard.places => l10n.yearReviewPicturePlaces,
        ReviewPictureCard.track => l10n.yearReviewPictureTrack,
      };

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.textScalerOf(context).scale(_minHeight);
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          // Fills the sheet, and scrolls on a screen too short for a picture
          // and its controls together.
          child: SizedBox(
            height: math.max(constraints.maxHeight, height),
            child: _content(context),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const inset = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    final png = _pictures[_keyOf(_card)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.yearReviewPictureTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: l10n.commonClose,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: inset,
          child: Stack(
            children: [
              Positioned.fill(child: _tabHighlight(theme.colorScheme)),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    for (final (index, card) in _cards.indexed)
                      Expanded(
                        child: AnimatedBuilder(
                          animation: _pages,
                          builder: (context, _) => _CardTab(
                            icon: _iconOf(card),
                            label: _labelOf(l10n, card),
                            selected: index == _index,
                            emphasis: 1 - _distance(index),
                            onTap: () => _goTo(index),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: ScaffoldMessenger(
            key: _messenger,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: PageView.builder(
                      controller: _pages,
                      physics: _busy == null
                          ? null
                          : const NeverScrollableScrollPhysics(),
                      itemCount: _cards.length,
                      onPageChanged: (index) => _select(() => _index = index),
                      itemBuilder: (context, index) => _preview(l10n, index),
                    ),
                  ),
                  for (final step in const [-1, 1])
                    Positioned(
                      top: _previewInsets.top,
                      bottom: _previewInsets.bottom,
                      left: step < 0 ? AppSpacing.xs : null,
                      right: step > 0 ? AppSpacing.xs : null,
                      child: Center(child: _arrow(l10n, step)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // Every caption is laid out and one is shown, so the picture above
        // keeps its size whichever card it is.
        Padding(
          padding: inset,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final card in _cards)
                ExcludeSemantics(
                  excluding: card != _card,
                  child: AnimatedOpacity(
                    opacity: card == _card ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: _caption(l10n, card),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: inset,
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(
                flex: 3,
                child: SegmentedButton<ReviewPictureFormat>(
                  showSelectedIcon: false,
                  expandedInsets: EdgeInsets.zero,
                  style: _segments(theme.colorScheme),
                  segments: [
                    for (final (format, label) in [
                      (
                        ReviewPictureFormat.story9By16,
                        l10n.reportShareStoryFormat,
                      ),
                      (
                        ReviewPictureFormat.post4By5,
                        l10n.reportSharePostFormat,
                      ),
                    ])
                      ButtonSegment(
                        value: format,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label, maxLines: 1),
                        ),
                      ),
                  ],
                  selected: {_format},
                  onSelectionChanged: _busy != null
                      ? null
                      : (value) => _select(() => _format = value.single),
                ),
              ),
              Expanded(
                flex: 2,
                child: SegmentedButton<ReviewPictureTheme>(
                  showSelectedIcon: false,
                  expandedInsets: EdgeInsets.zero,
                  style: _segments(theme.colorScheme),
                  segments: [
                    ButtonSegment(
                      value: ReviewPictureTheme.light,
                      icon: const Icon(Icons.light_mode_rounded),
                      tooltip: l10n.themeLight,
                    ),
                    ButtonSegment(
                      value: ReviewPictureTheme.dark,
                      icon: const Icon(Icons.dark_mode_rounded),
                      tooltip: l10n.themeDark,
                    ),
                  ],
                  selected: {_theme},
                  onSelectionChanged: _busy != null
                      ? null
                      : (value) => _select(() => _themeChoice = value.single),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: inset,
          child: ShareActionRow(
            // A menu opened for one picture must not act on the next.
            key: ValueKey(_keyOf(_card)),
            offerInstagram: _instagram[_instagramMode] ?? false,
            busy: _busy,
            onAction: png == null
                ? null
                : (action, origin) => unawaited(_export(png, action, origin)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  static ButtonStyle _segments(ColorScheme colors) => SegmentedButton.styleFrom(
    side: BorderSide.none,
    backgroundColor: colors.surfaceContainerHighest,
    selectedBackgroundColor: colors.primaryContainer,
    selectedForegroundColor: colors.onPrimaryContainer,
  );

  /// What the picture shows or, for the movement, what it gives away.
  Widget _caption(AppLocalizations l10n, ReviewPictureCard card) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final month = widget.review.track?.lastMonth?.month;
    if (card != ReviewPictureCard.track || month == null) {
      return Text(
        switch (card) {
          ReviewPictureCard.usage => l10n.yearReviewPictureUsageCaption,
          ReviewPictureCard.places => l10n.yearReviewPicturePlacesCaption,
          _ => l10n.yearReviewPictureSummaryCaption,
        },
        style: style,
        textAlign: TextAlign.center,
      );
    }
    return Row(
      spacing: AppSpacing.sm,
      children: [
        Icon(
          Icons.privacy_tip_outlined,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        Expanded(
          child: Text(l10n.yearReviewPictureTrackNote(month), style: style),
        ),
      ],
    );
  }

  static IconData _iconOf(ReviewPictureCard card) => switch (card) {
    ReviewPictureCard.summary => Icons.auto_awesome_rounded,
    ReviewPictureCard.usage => Icons.schedule_rounded,
    ReviewPictureCard.places => Icons.map_rounded,
    ReviewPictureCard.track => Icons.route_rounded,
  };

  /// Where the pages are, in cards; fractional while they move.
  double get _page => _pages.hasClients && _pages.position.haveDimensions
      ? _pages.page ?? _index.toDouble()
      : _index.toDouble();

  /// How far the card at [index] is from the middle, 0 to 1.
  double _distance(int index) => (_page - index).abs().clamp(0, 1).toDouble();

  /// The fill behind the chosen tab, which travels with the pages.
  Widget _tabHighlight(ColorScheme colors) => LayoutBuilder(
    builder: (context, constraints) {
      final stride = (constraints.maxWidth + AppSpacing.sm) / _cards.length;
      return AnimatedBuilder(
        animation: _pages,
        builder: (context, fill) => Transform.translate(
          offset: Offset(
            stride * _page.clamp(0, _cards.length - 1).toDouble(),
            0,
          ),
          child: fill,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: stride - AppSpacing.sm,
            height: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: AppRadius.medium,
              ),
            ),
          ),
        ),
      );
    },
  );

  /// The button to the previous ([step] -1) or next (1) picture.
  ///
  /// It gives way outwards while the pages move, and slides off where there is
  /// no picture on that side.
  Widget _arrow(AppLocalizations l10n, int step) {
    final target = _index + step;
    final exists = target >= 0 && target < _cards.length;
    return IgnorePointer(
      ignoring: !exists,
      child: AnimatedBuilder(
        animation: _pages,
        builder: (context, _) {
          final remaining = step < 0 ? _page : _cards.length - 1 - _page;
          final shown = remaining.clamp(0, 1).toDouble();
          final moving = math.sin(math.pi * _page).abs();
          return Transform.translate(
            offset: Offset(
              step * AppSpacing.sm * (moving + 2 * (1 - shown)),
              0,
            ),
            child: _GlassArrow(
              icon: step < 0
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_forward_ios_rounded,
              tooltip: exists ? _labelOf(l10n, _cards[target]) : null,
              shown: shown,
              dimmed: _busy != null,
              onPressed: exists && _busy == null ? () => _goTo(target) : null,
            ),
          );
        },
      ),
    );
  }

  Widget _preview(AppLocalizations l10n, int index) {
    final card = _cards[index];
    final key = _keyOf(card);
    final failed = _pictures.containsKey(key) && _pictures[key] == null;
    final ready = _pictures[key];
    final shown = ready ?? _lastShown[card];
    final colors = Theme.of(context).colorScheme;

    final Widget child;
    if (failed) {
      child = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.yearReviewPictureFailed, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => _retry(key),
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    } else if (shown == null) {
      child = Center(
        child: MediaQuery.disableAnimationsOf(context)
            ? Icon(
                Icons.hourglass_empty_rounded,
                semanticLabel: l10n.commonLoading,
              )
            : CircularProgressIndicator(semanticsLabel: l10n.commonLoading),
      );
    } else {
      child = AnimatedOpacity(
        opacity: ready == null ? 0.5 : 1,
        duration: const Duration(milliseconds: 150),
        child: Image.memory(
          shown,
          semanticLabel: _labelOf(l10n, card),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }

    final picture = GestureDetector(
      onTap: index == _index ? null : () => _goTo(index),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.large,
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.18),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadius.large,
          child: ColoredBox(
            color: colors.surfaceContainerHighest,
            child: child,
          ),
        ),
      ),
    );

    // The one in the middle is the one that is shared; the others step back.
    return AnimatedBuilder(
      animation: _pages,
      builder: (context, picture) {
        final distance = _distance(index);
        return Opacity(
          opacity: 1 - 0.45 * distance,
          child: Transform.scale(scale: 1 - 0.1 * distance, child: picture),
        );
      },
      child: Padding(
        padding: _previewInsets,
        child: Center(
          child: AspectRatio(aspectRatio: _format.aspectRatio, child: picture),
        ),
      ),
    );
  }
}

/// A small frosted disc with a chevron, which shrinks a little under a finger.
class _GlassArrow extends StatelessWidget {
  const _GlassArrow({
    required this.icon,
    required this.tooltip,
    required this.shown,
    required this.dimmed,
    required this.onPressed,
  });

  static const _size = 36.0;

  final IconData icon;
  final String? tooltip;

  /// How much of it is there, 0 to 1. Fades the glass and the chevron apart:
  /// an [Opacity] over a [BackdropFilter] leaves it nothing to blur.
  final double shown;
  final bool dimmed;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Tinted towards the ink, so that it shows on the bare sheet as well.
    final tint = Color.alphaBlend(
      colors.onSurface.withValues(alpha: 0.08),
      colors.surface.withValues(alpha: 0.55),
    );
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size.square(_size)),
        minimumSize: const WidgetStatePropertyAll(Size.square(_size)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStatePropertyAll(
          colors.onSurface.withValues(alpha: dimmed ? 0.38 : 0.8),
        ),
        backgroundBuilder: (context, states, child) => AnimatedScale(
          scale: states.contains(WidgetState.pressed) ? 0.88 : 1,
          duration: AppMotion.fast,
          curve: Curves.easeOut,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16 * shown, sigmaY: 16 * shown),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tint.withValues(alpha: tint.a * shown),
                  border: states.contains(WidgetState.focused)
                      ? Border.all(color: colors.primary, width: 2)
                      : null,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
      icon: Opacity(opacity: shown, child: Icon(icon, size: 16)),
    );
  }
}

/// One picture's tab: an icon over its name. The fill behind the chosen one is
/// drawn by the sheet, since it moves between tabs.
class _CardTab extends StatelessWidget {
  const _CardTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.emphasis,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;

  /// How much of the fill is behind this tab, 0 to 1.
  final double emphasis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = Color.lerp(
      colors.onSurfaceVariant,
      colors.onPrimaryContainer,
      emphasis,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.medium,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                Icon(icon, size: 22, color: ink),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
