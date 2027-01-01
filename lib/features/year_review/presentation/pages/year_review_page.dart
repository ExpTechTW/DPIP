/// The year-in-review story — nine full-screen cards, one year.
///
/// The page itself is a thin shell: [AsyncView] loads [YearReview] once, and
/// the story below it draws whatever the review holds. Nothing on this screen
/// fetches; the numbers were assembled by `YearReviewRepositoryImpl` from this
/// device's own history, which is why the intro card says so and why the share
/// button exports a picture rather than a document.
///
/// ## Motion
///
/// The story is meant to be watched, not read, so it has three layers of
/// movement and they are on different clocks on purpose:
///
///  - **Entrance** — each card animates in when it *becomes active*, not when
///    it is built. `PageView` builds the next card during the swipe, so an
///    animation started at build time is already over by the time the card is
///    on screen. `_onPageChanged` (the page landing) flips `active`, and the
///    card's own controller does the rest.
///  - **Background** — one slow loop owned by the story (12 s) drifts a
///    gradient and three soft blobs, so no two seconds of a card look identical.
///  - **Progress** — the Instagram-style segments that also drive auto-advance.
///
/// A long press pauses the first and third (the background is decoration and
/// keeps drifting); the share sheet pauses the same two.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/year_review/domain/review_picture.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:dpip/features/year_review/domain/year_review_repository.dart';
import 'package:dpip/features/year_review/presentation/widgets/review_picture_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/seismic/intensity.dart';
import 'package:dpip/shared/seismic/intensity_colors.dart';
import 'package:dpip/shared/widgets/async_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// The length of one lap around Taiwan, the review's unit for "how far".
///
/// 1,200 km is the island's ~1,200 km coastline — a number people here use to
/// size a trip, and the one the GPS card compares the year's distance with.
const double taiwanLoopKm = 1200;

/// How long a card takes to fully arrive.
///
/// Long enough that a staggered reveal reads as one gesture rather than a
/// flicker, short enough that the story is not waiting on it: the next tap is
/// always accepted, and a card replaced mid-reveal simply starts again.
const Duration yearReviewEntrance = Duration(milliseconds: 1400);

/// The background loop — one lazy lap of the drifting gradient and blobs.
const Duration yearReviewBackgroundLoop = Duration(seconds: 12);

/// How long each card is shown before the story moves on by itself.
const Duration yearReviewCardDwell = Duration(seconds: 12);

/// One turn of the cube, whether a tap or a swipe started it.
///
/// Longer than the app's standard transition because a rotation shows more
/// than a slide: one that is too quick reads as a glitch rather than as a
/// movement.
const Duration yearReviewPageTurn = Duration(milliseconds: 450);

/// One confetti burst.
const Duration yearReviewConfetti = Duration(milliseconds: 1600);

/// Full-screen story of one year.
class YearReviewPage extends StatelessWidget {
  const YearReviewPage({super.key, this.year});

  /// The year to review; null reviews the current Taipei year (a link without
  /// `?year=`).
  final int? year;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<YearReviewRepository>();
    final resolved = year ?? AppTime.utc8.year;
    return Scaffold(
      body: AsyncView<YearReview>(
        future: () => repository.load(resolved),
        builder: (context, review) => _Story(review: review),
      ),
    );
  }
}

/// The nine cards, in order. The order is the story's arc, and the index is
/// how a card knows which palette and which reveal stagger it owns.
enum _CardKind {
  intro,
  usage,
  track,
  places,
  weather,
  quakes,
  quakeMonths,
  taiwanQuakes,
  summary,
}

/// The pager's physics: clamped at both ends, with a firmer settle.
///
/// After a swipe, the page snaps to rest on [spring]. The framework default is
/// soft and slightly overdamped (stiffness 100, ratio 1.1), and its long tail
/// held the card short of rest for most of a second. A card only arrives (its
/// entrance and haptic start) at rest, so a swipe felt slower than a tap's
/// fixed turn. Critically damped at 400, it settles in about the same time as
/// [yearReviewPageTurn], and still without overshooting.
class _StoryPhysics extends ClampingScrollPhysics {
  const _StoryPhysics({super.parent});

  @override
  _StoryPhysics applyTo(ScrollPhysics? ancestor) =>
      _StoryPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: 0.5, stiffness: 400);
}

/// The pager, the progress bars, the tap zones and the clocks.
class _Story extends StatefulWidget {
  const _Story({required this.review});

  final YearReview review;

  @override
  State<_Story> createState() => _StoryState();
}

class _StoryState extends State<_Story> with TickerProviderStateMixin {
  /// One entry per [_CardKind]; kept in step by the page test, which walks
  /// them all, and by the assert in [build].
  static const int _cardCount = 9;

  late final PageController _pages = PageController()..addListener(_onScroll);

  /// The segmented progress bar, and the story's own clock: one card per fill.
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: yearReviewCardDwell,
  );

  /// The background drift, shared by every card so the whole story breathes
  /// together instead of each card starting its own loop.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: yearReviewBackgroundLoop,
  );

  /// Why the story is paused, so one reason ending cannot resume over another
  /// (a long press released while the share sheet is still up).
  final Set<String> _pauses = {};

  int _index = 0;

  /// The page a tap-started turn is heading for, while it is under way.
  ///
  /// [_index] only changes halfway through a turn, so taps counted from it
  /// all aimed at the same page until then: three quick taps on the left
  /// re-aimed one turn three times instead of going back three cards.
  int? _turningTo;

  /// One per card: while a card is turning, the cube rotates a picture of it
  /// rather than the live card.
  ///
  /// Impeller has open bugs with exactly what a card is made of under a
  /// perspective matrix — a gradient renders wrong (flutter/flutter#163811),
  /// clipped scroll-view text flickers (#196099) — and they showed as a rare
  /// one-frame flash mid-turn. A snapshot is one textured quad, which a
  /// perspective draws correctly. It is also what Android's zoom page
  /// transition does, for the same reason.
  final List<SnapshotController> _snapshots = List.generate(
    _cardCount,
    (_) => SnapshotController(),
  );
  bool _started = false;

  /// False when the OS asks for no animations (iOS Reduce Motion, Android's
  /// remove-animations): cards then appear at their end state, the background
  /// stops looping and the pages stop zooming.
  bool _animate = true;

  @override
  void dispose() {
    _progress.dispose();
    _loop.dispose();
    _pages.dispose();
    for (final snapshot in _snapshots) {
      snapshot.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = !MediaQuery.disableAnimationsOf(context);
    if (!_started) {
      _started = true;
      _progress.addStatusListener(_onProgressStatus);
      if (_animate) _loop.repeat();
      _restartProgress();
      return;
    }
    if (_animate && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!_animate && _loop.isAnimating) {
      _loop.stop();
      _loop.value = 0;
    }
  }

  /// A card's dwell ran out: move on, or stay on the last one with its bar
  /// full rather than looping the story back to the start.
  void _onProgressStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_index >= _cardCount - 1) return;
    _step(1);
  }

  void _restartProgress() {
    if (_index >= _cardCount - 1) {
      _progress.stop();
      _progress.value = 1;
      return;
    }
    if (_pauses.isEmpty) {
      _progress.forward(from: 0);
    } else {
      _progress.value = 0;
    }
  }

  void _pause(String reason) {
    _pauses.add(reason);
    _progress.stop();
  }

  void _resume(String reason) {
    _pauses.remove(reason);
    if (_pauses.isNotEmpty) return;
    if (_index < _cardCount - 1) _progress.forward();
  }

  /// Turns [by] cards from wherever the story is heading — the page an
  /// unfinished turn is going to, else the current one — so taps stack up.
  void _step(int by) {
    final from = _turningTo ?? _index;
    final target = (from + by).clamp(0, _cardCount - 1);
    // Already there — a tap on the right of the last card, or the left of the
    // first, simply does nothing.
    if (target == from) return;
    _turningTo = target;
    _pages.animateToPage(
      target,
      duration: yearReviewPageTurn,
      curve: Curves.easeInOutCubic,
    );
  }

  /// Forgets the turn's target once the pager is standing on it.
  ///
  /// Not when the turn's future completes: every tap's pointer-down holds the
  /// scroll, which ends the running turn early, so the target would be gone
  /// by the time the tap that should build on it arrives.
  ///
  /// Also where a card *lands*: the card counts as arrived (its entrance,
  /// haptic and dwell start) when the pager stands on it, not when
  /// `onPageChanged` fires halfway through the turn — the turning card is a
  /// frozen snapshot, and an entrance started under it would jump ahead the
  /// moment the live card replaced the picture.
  void _onScroll() {
    for (var index = 0; index < _cardCount; index++) {
      _snapshots[index].allowSnapshotting = _animate && _deltaOf(index) != 0;
    }
    final page = _pages.page;
    if (page == null || page != page.roundToDouble()) return;
    final landed = page.round();
    if (_turningTo == landed) _turningTo = null;
    if (landed == _index) return;
    // Scroll positions can also move during layout (a resize), where a
    // setState is not allowed; the arrival then waits one frame.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && landed != _index) _onPageChanged(landed);
      });
    } else {
      _onPageChanged(landed);
    }
  }

  /// Behind the cube: the start colour of the cards either side of the
  /// scroll position. The faces normally cover it completely, but a frame
  /// where they did not showed as a black (scrim) or white (surface) flash;
  /// in the cards' own colours such a gap is invisible.
  Color _backdropOf(ColorScheme scheme) {
    final page = _pages.hasClients && _pages.position.hasContentDimensions
        ? _pages.page ?? _index.toDouble()
        : _index.toDouble();
    final lower = page.floor().clamp(0, _cardCount - 1);
    final upper = page.ceil().clamp(0, _cardCount - 1);
    return Color.lerp(
      _paletteOf(scheme, _CardKind.values[lower]).start,
      _paletteOf(scheme, _CardKind.values[upper]).start,
      page - page.floorToDouble(),
    )!;
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    HapticFeedback.selectionClick();
    _restartProgress();
  }

  /// The page's **signed** distance from where it sits at rest: 0 at rest, ±1 a
  /// full turn away. The sign is which way it is turning.
  double _deltaOf(int index) {
    final page = _pages.hasClients && _pages.position.hasContentDimensions
        ? _pages.page
        : null;
    return ((page ?? index.toDouble()) - index).clamp(-1.0, 1.0);
  }

  /// Wraps a page in the cube: it turns away around the edge nearest the
  /// centre of the screen.
  ///
  /// No shade on the turning faces. A scrim over them (up to 45 %) dimmed the
  /// whole screen mid-turn, and on the two inverse-surface quake cards, which
  /// are near-black already, that read as the screen blacking out.
  ///
  /// A rotation of π/2 radians puts a page exactly edge-on, which is what makes
  /// the pages feel like the faces of one solid object rather than a stack of
  /// slides. The perspective entry on `(3, 2)` is what gives that rotation a
  /// vanishing point; without it the edges stay parallel and it reads flat.
  Widget _withCube(int index, Widget child) {
    if (!_animate) return child;
    return AnimatedBuilder(
      animation: _pages,
      child: child,
      builder: (context, child) {
        final delta = _deltaOf(index);
        // The same Transform → snapshot → card shape at rest as mid-turn.
        // Swapping the card in and out of a wrapper reparents it, which throws
        // its State away: every card replayed its entrance (and its confetti
        // and haptics) the moment it landed. At rest the matrix is a plain
        // identity, which `RenderTransform` paints without a layer.
        return Transform(
          alignment: delta > 0 ? Alignment.centerRight : Alignment.centerLeft,
          transform: delta == 0
              ? Matrix4.identity()
              : (Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(-delta * math.pi / 2)),
          child: SnapshotWidget(
            controller: _snapshots[index],
            // Falls back to the live card rather than throwing, should a card
            // ever hold a platform view.
            mode: SnapshotMode.permissive,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final palette = _paletteOf(scheme, _CardKind.values[_index]);
    final active = _index;
    // The two lists have to agree, or a card would be built with somebody
    // else's palette and the story would end one tap early.
    assert(_cardCount == _CardKind.values.length);

    final cards = <Widget>[
      _IntroCard(
        review: widget.review,
        active: active == 0,
        animate: _animate,
        loop: _loop,
      ),
      _UsageCard(
        usage: widget.review.usage,
        active: active == 1,
        animate: _animate,
        loop: _loop,
      ),
      _TrackCard(
        track: widget.review.track,
        active: active == 2,
        animate: _animate,
        loop: _loop,
      ),
      _PlacesCard(
        places: widget.review.places,
        active: active == 3,
        animate: _animate,
        loop: _loop,
      ),
      _WeatherCard(
        weather: widget.review.weather,
        active: active == 4,
        animate: _animate,
        loop: _loop,
      ),
      _QuakeCard(
        quakes: widget.review.quakes,
        active: active == 5,
        animate: _animate,
        loop: _loop,
      ),
      _QuakeMonthsCard(
        quakes: widget.review.quakes,
        active: active == 6,
        animate: _animate,
        loop: _loop,
      ),
      _NationwideQuakesCard(
        nationwide: widget.review.nationwideQuakes,
        active: active == 7,
        animate: _animate,
        loop: _loop,
      ),
      _SummaryCard(
        review: widget.review,
        active: active == 8,
        animate: _animate,
        loop: _loop,
        onSharingChanged: (sharing) =>
            sharing ? _pause('share') : _resume('share'),
      ),
    ];

    return AnimatedBuilder(
      animation: _pages,
      builder: (context, child) =>
          ColoredBox(color: _backdropOf(scheme), child: child),
      child: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Stories' tap zones: the right two thirds go forward, the left
            // third back, and swiping does the same thing.
            onTapUp: (details) {
              final width = MediaQuery.sizeOf(context).width;
              if (details.localPosition.dx < width / 3) {
                _step(-1);
              } else {
                _step(1);
              }
            },
            // Holding a story is how you stop it to look at something. The
            // tick is the only cue here: there is no movement to accompany it,
            // and starting a pause is a key moment in a story.
            onLongPressStart: (_) {
              _pause('press');
              HapticFeedback.selectionClick();
            },
            onLongPressEnd: (_) => _resume('press'),
            // A finger drag takes the pager over from any tap-started turn.
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (notification) {
                if (notification.dragDetails != null) _turningTo = null;
                return false;
              },
              child: PageView(
                controller: _pages,
                // Clamped, not the platform default: iOS's bounce lets the last
                // card slide over the edge and spring back, which reads as "there
                // is another card" when there is not.
                physics: const _StoryPhysics(),
                children: [
                  for (var index = 0; index < _cardCount; index++)
                    _withCube(index, cards[index]),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _StoryProgress(
                    index: _index,
                    count: _cardCount,
                    progress: _progress,
                    ink: palette.ink,
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: palette.ink),
                    tooltip: l10n.yearReviewClose,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Each card's colours, all of them [ColorScheme] roles.
///
/// Eight cards on the same pale gradient read as one long card; a palette per
/// card is what makes them eight. [ink] is the role that contrasts with [start]
/// and [end], and every piece of text, every bar and every ring on the card
/// draws from it, so a new element cannot be added in a colour nobody checked.
class _Palette {
  const _Palette({required this.start, required this.end, required this.ink});

  final Color start;
  final Color end;
  final Color ink;

  List<Color> get colors => [start, end];

  /// For labels and secondary text, which must not compete with the numbers.
  Color get mutedInk => ink.withValues(alpha: 0.72);
}

_Palette _paletteOf(ColorScheme scheme, _CardKind kind) => switch (kind) {
  _CardKind.intro => _Palette(
    start: scheme.primary,
    end: scheme.tertiary,
    ink: scheme.onPrimary,
  ),
  _CardKind.usage => _Palette(
    start: scheme.secondary,
    end: scheme.primary,
    ink: scheme.onSecondary,
  ),
  _CardKind.track => _Palette(
    start: scheme.tertiary,
    end: scheme.secondary,
    ink: scheme.onTertiary,
  ),
  _CardKind.places => _Palette(
    start: scheme.secondary,
    end: scheme.tertiary,
    ink: scheme.onSecondary,
  ),
  _CardKind.weather => _Palette(
    start: scheme.primary,
    end: scheme.secondary,
    ink: scheme.onPrimary,
  ),
  // The intensity colour is sampled in the badge, not here: as a page
  // background it fights every label on it. The inverse surface is the one role
  // that is guaranteed to contrast with its own ink in both brightnesses.
  _CardKind.quakes => _Palette(
    start: scheme.inverseSurface,
    end: scheme.primary,
    ink: scheme.onInverseSurface,
  ),
  _CardKind.quakeMonths => _Palette(
    start: scheme.inverseSurface,
    end: scheme.tertiary,
    ink: scheme.onInverseSurface,
  ),
  _CardKind.taiwanQuakes => _Palette(
    start: scheme.tertiary,
    end: scheme.primary,
    ink: scheme.onTertiary,
  ),
  _CardKind.summary => _Palette(
    start: scheme.primary,
    end: scheme.tertiary,
    ink: scheme.onPrimary,
  ),
};

/// One bar per card: full behind, filling on the current one, empty ahead.
class _StoryProgress extends StatelessWidget {
  const _StoryProgress({
    required this.index,
    required this.count,
    required this.progress,
    required this.ink,
  });

  final int index;
  final int count;
  final Animation<double> progress;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var segment = 0; segment < count; segment++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs / 4,
              ),
              child: ClipRRect(
                borderRadius: AppRadius.small,
                child: SizedBox(
                  height: AppSpacing.xs,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: ink.withValues(alpha: 0.25)),
                      if (segment < index)
                        ColoredBox(color: ink)
                      else if (segment == index)
                        AnimatedBuilder(
                          animation: progress,
                          builder: (context, _) => Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress.value,
                              heightFactor: 1,
                              child: ColoredBox(color: ink),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The drifting background: a gradient and three soft blobs, one loop.
///
/// Its own [RepaintBoundary], because it repaints every frame and the card on
/// top of it does not — without the boundary the content would be rasterised
/// again sixty times a second for a decoration.
class _CardBackground extends StatelessWidget {
  const _CardBackground({
    required this.palette,
    required this.loop,
    required this.animate,
    required this.child,
  });

  final _Palette palette;
  final Animation<double> loop;
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: animate
                  ? loop
                  : const AlwaysStoppedAnimation<double>(0),
              builder: (context, _) {
                final t = animate ? loop.value : 0.0;
                final angle = t * 2 * math.pi;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(math.cos(angle), math.sin(angle) * 0.7),
                      end: Alignment(-math.cos(angle), -math.sin(angle) * 0.7),
                      colors: palette.colors,
                    ),
                  ),
                  child: CustomPaint(
                    painter: _BlobPainter(t: t, ink: palette.ink),
                    child: const SizedBox.expand(),
                  ),
                );
              },
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Three large, soft circles drifting on nested sines.
///
/// Radial gradients at 12 % ink, no blur: a blur here would be a GPU pass per
/// frame for something nobody looks at directly.
class _BlobPainter extends CustomPainter {
  const _BlobPainter({required this.t, required this.ink});

  final double t;
  final Color ink;

  static const int _blobs = 3;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _blobs; i++) {
      final phase = t * 2 * math.pi + i * 2 * math.pi / _blobs;
      // Whole-number frequencies only: the loop wraps from 1 back to 0, and a
      // fractional one (this was 1.3) leaves the blobs somewhere else at 0
      // than at 1 — every twelve seconds they jumped, and the dark circles
      // snapping across the card read as the story flashing and restarting.
      final center = Offset(
        size.width * (0.5 + 0.34 * math.cos(phase)),
        size.height * (0.46 + 0.26 * math.sin(phase * 2 + i)),
      );
      final radius = size.shortestSide * (0.42 + 0.05 * i);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [ink.withValues(alpha: 0.12), ink.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t || old.ink != ink;
}

/// The frame every card shares: background, safe area, centred content that
/// never bounces.
class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.child, this.fitsScreen = false});

  final Widget child;

  /// Whether the card is scaled down to the screen instead of scrolling.
  final bool fitsScreen;

  @override
  Widget build(BuildContext context) {
    if (fitsScreen) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // The width is set, or the box would lay the card out on one
                // endless line and shrink that.
                child: SizedBox(
                  width: math.min(constraints.maxWidth, AppSpacing.xxl * 16),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          // A card that fits must not wobble when it is dragged; the story's
          // only vertical gesture is the scroll of a card that overflows.
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppSpacing.xxl * 16),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Everything a card needs from the story.
abstract class _CardShell extends StatefulWidget {
  const _CardShell({
    required this.active,
    required this.animate,
    required this.loop,
  });

  /// Whether this card is the one on screen. The entrance animation starts
  /// when this turns true and rewinds when it turns false, so a card the user
  /// comes back to arrives again.
  final bool active;

  /// False when the OS asks for no animations.
  final bool animate;

  /// The story's background loop, handed to the card's own decoration.
  final Animation<double> loop;
}

/// Owns one card's entrance clock and draws its background.
abstract class _CardShellState<T extends _CardShell> extends State<T>
    with SingleTickerProviderStateMixin {
  late final AnimationController entrance = AnimationController(
    vsync: this,
    duration: yearReviewEntrance,
  );

  /// This card's haptic cues, re-armed every time the card comes back.
  final _HapticCue _cues = _HapticCue();

  /// This card's colours.
  _Palette paletteOf(BuildContext context);

  /// Whether this card must show whole, without scrolling, on any screen.
  bool get fitsScreen => false;

  /// This card's content, already wrapped in [_Reveal]s.
  Widget content(BuildContext context, _Palette palette);

  /// Called on every tick of [entrance], for the cards whose haptics or effects
  /// are keyed to the entrance clock. Default: nothing.
  void onEntranceCue() {}

  /// Fires [fire] once per run, the first time the card's clock passes [at].
  ///
  /// Silent while the card is not the one on screen, and while motion is off: a
  /// buzz that arrives with no movement behind it is a buzz the user cannot
  /// attribute to anything. One deliberate exception lives in [_StoryState]:
  /// the page-landing tap still ticks with motion off.
  void cueAt(double at, String cue, VoidCallback fire) {
    if (!widget.active || !widget.animate) return;
    _cues.whenReached(entrance.value, at, cue, fire);
  }

  /// Drawn over the whole card, above the content and outside its scroll view
  /// — which clips, so a burst inside it would stop at the content's edges.
  /// Default: nothing.
  Widget? overlay(BuildContext context, _Palette palette) => null;

  /// Horizontal offset for this card's *content*, for the one card that shakes.
  /// The background does not move: it is the page, not the thing vibrating.
  double contentShiftX() => 0;

  @override
  void initState() {
    super.initState();
    entrance.addListener(_onEntranceTick);
    if (!widget.animate) {
      entrance.value = 1;
    } else if (widget.active) {
      entrance.forward();
    }
  }

  void _onEntranceTick() => onEntranceCue();

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _cues.rearm();
    if (!widget.animate) {
      entrance
        ..stop()
        ..value = 1;
      return;
    }
    if (widget.active && !oldWidget.active) {
      entrance.forward(from: 0);
    } else if (!widget.active && oldWidget.active) {
      // `reset` drops the clock to 0; the cue thresholds are all above it, so
      // nothing fires on the way out — and the re-arm above already dropped
      // the record, so the next arrival fires again.
      entrance.reset();
    }
  }

  @override
  void dispose() {
    entrance.removeListener(_onEntranceTick);
    entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final frame = AnimatedBuilder(
      animation: entrance,
      // The frame is passed through, so a shake moves the finished layout
      // instead of rebuilding it.
      child: _CardFrame(
        fitsScreen: fitsScreen,
        child: content(context, palette),
      ),
      builder: (context, child) =>
          Transform.translate(offset: Offset(contentShiftX(), 0), child: child),
    );
    final over = overlay(context, palette);
    return _CardBackground(
      palette: palette,
      loop: widget.loop,
      animate: widget.animate,
      child: over == null
          ? frame
          : Stack(
              children: [
                frame,
                Positioned.fill(child: over),
              ],
            ),
    );
  }
}

/// One card's haptic cues: each fires once per entrance run.
///
/// A cue at each trigger site would mean a `Set` per card anyway, and would make
/// "did this fire already?" a question every new trigger has to remember. Apple
/// treats haptics as a handful of key moments, so the rules live here instead:
/// one record per run ([rearm]), one firing per cue
/// ([whenReached]).
class _HapticCue {
  final Set<String> _fired = <String>{};

  /// Starts a new run: every cue is available again.
  void rearm() => _fired.clear();

  /// Calls [fire] once, when [value] has reached [at].
  void whenReached(double value, double at, String cue, VoidCallback fire) {
    if (value < at) return;
    if (!_fired.add(cue)) return;
    fire();
  }
}

/// Fades, lifts and scales one element in on the card's clock.
///
/// The stagger is the card's whole rhythm: index 0 arrives first, and each
/// following index starts 8 % of the entrance later, so the content reads top
/// to bottom without anything waiting on anything else.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.index,
    required this.animation,
    required this.child,
  });

  /// Position in the card's reveal order.
  final int index;

  /// The card's entrance controller.
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = (index * 0.08).clamp(0.0, 0.85);
    final end = (start + 0.45).clamp(0.0, 1.0);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = _staggered(animation, start, end);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: FractionalTranslation(
            translation: Offset(0, 0.15 * (1 - t)),
            child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
          ),
        );
      },
    );
  }
}

/// [animation] between [start] and [end], as a 0 → 1 value bent by [curve].
///
/// A plain [Interval] transform rather than a [CurvedAnimation]: the latter
/// subscribes to its parent and has to be disposed, and these are read in
/// build.
///
/// The window is clamped into the controller's 0 → 1 range here, once, because
/// callers compute it by adding a stagger to a start — the last bars of the
/// hour histogram land past 1.0, and [Interval] asserts `end <= 1.0`. A window
/// that collapses to a point is a step rather than a division by zero.
double _staggered(
  Animation<double> animation,
  double start,
  double end, [
  Curve curve = Curves.easeOutCubic,
]) {
  final from = start.clamp(0.0, 1.0);
  final to = end.clamp(from, 1.0);
  if (to <= from) return animation.value >= from ? 1.0 : 0.0;
  return curve.transform(Interval(from, to).transform(animation.value));
}

/// A number that counts up on the card's clock, with a small pop.
class _BigNumber extends StatelessWidget {
  const _BigNumber({
    required this.value,
    required this.controller,
    required this.style,
    this.decimals = 0,
  });

  final double value;
  final Animation<double> controller;
  final TextStyle? style;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final label = value.toStringAsFixed(decimals);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final count = Curves.easeOutExpo.transform(
          Interval(0, 0.6).transform(controller.value),
        );
        final pop = Curves.easeOutBack.transform(
          Interval(0, 0.35).transform(controller.value),
        );
        final text = Text(
          (value * count).toStringAsFixed(decimals),
          style: style,
          // The count-up is decoration; the final value is what the card
          // says.
          semanticsLabel: label,
        );
        return Transform.scale(
          scale: 0.8 + 0.2 * pop,
          child: _Shimmer(
            controller: controller,
            base: style?.color,
            child: text,
          ),
        );
      },
    );
  }
}

/// One diagonal gleam across a number once its count-up has landed.
///
/// Driven by the card's own clock (0.55 → 1.0, about 630 ms of a 1400 ms
/// entrance), so a card owns exactly one controller however many effects it
/// has. At either end of the sweep there is no `ShaderMask` at all: a shader is
/// an extra layer, and a number that is not gleaming has no reason to cost
/// one.
class _Shimmer extends StatelessWidget {
  const _Shimmer({
    required this.controller,
    required this.base,
    required this.child,
  });

  final Animation<double> controller;

  /// The ink the sweep travels through; the band itself is this at lower
  /// opacity, which reads as a highlight without inventing a colour.
  final Color? base;
  final Widget child;

  static const Interval _window = Interval(0.55, 1);

  @override
  Widget build(BuildContext context) {
    final ink = base ?? Theme.of(context).colorScheme.onSurface;
    final sweep = _window.transform(controller.value);
    if (sweep <= 0 || sweep >= 1) return child;

    // Five stops with the band at [sweep]: ink, ink, gleam, ink, ink. Clamped
    // so the list is always non-decreasing, which `LinearGradient` asserts.
    final band = sweep.clamp(0.0, 1.0);
    final stops = <double>[
      0,
      (band - 0.12).clamp(0.0, 1.0),
      band,
      (band + 0.12).clamp(0.0, 1.0),
      1,
    ];
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [ink, ink, ink.withValues(alpha: 0.4), ink, ink],
        stops: stops,
      ).createShader(bounds),
      child: child,
    );
  }
}

/// One confetti burst, over the card it belongs to.
///
/// Its own controller, because it fires at a moment of the card's choosing and
/// outlives the card's entrance: the burst is 1600 ms and the entrance 1400. The
/// widget owns the particles, the [AnimationController] and the fade; the card
/// owns *when* ([_ConfettiState.burst]), so two cards can punctuate two
/// different moments without sharing a clock.
class _Confetti extends StatefulWidget {
  const _Confetti({
    super.key,
    required this.origin,
    required this.palette,
    required this.seed,
    required this.animate,
  });

  /// Where the burst starts, as a fraction of the card (centre is `(0, 0)`).
  final Alignment origin;
  final _Palette palette;

  /// Fixed per card, so the same card bursts the same way every time.
  final int seed;

  /// False when the OS asks for no animations: then there is nothing to paint
  /// and not even a layer to keep.
  final bool animate;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: yearReviewConfetti,
  );

  late final List<_Particle> _particles = _burstParticles();

  /// Starts the burst from the beginning, so a revisited card bursts again.
  void burst() {
    if (!widget.animate) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// ~60 particles: a short throw upward and outward, then gravity.
  ///
  /// Colours come from the scheme's containers and the card's own ink, never
  /// from a literal: confetti is the one place in the app where a rainbow is
  /// tempting, and a theme that is retinted would leave it behind.
  List<_Particle> _burstParticles() {
    final scheme = Theme.of(context).colorScheme;
    final random = math.Random(widget.seed);
    final colours = [
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
      widget.palette.ink,
    ];
    final origin = Offset((widget.origin.x + 1) / 2, (widget.origin.y + 1) / 2);

    return [
      for (var i = 0; i < 60; i++)
        _Particle(
          origin: Offset(
            origin.dx + (random.nextDouble() - 0.5) * 0.2,
            origin.dy + (random.nextDouble() - 0.5) * 0.12,
          ),
          velocity: Offset(
            (random.nextDouble() - 0.5) * 0.8,
            -0.5 - random.nextDouble() * 0.6,
          ),
          spin: (random.nextDouble() - 0.5) * 12,
          colour: colours[random.nextInt(colours.length)],
          size: 4 + random.nextDouble() * 5,
          round: random.nextBool(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            // Named for the test that proves a reduce-motion launch paints no
            // confetti at all.
            key: const ValueKey('yearReviewConfetti'),
            painter: _ConfettiPainter(
              t: _controller.value,
              particles: _particles,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// One piece of confetti, in fractional card coordinates.
class _Particle {
  const _Particle({
    required this.origin,
    required this.velocity,
    required this.spin,
    required this.colour,
    required this.size,
    required this.round,
  });

  /// Fraction of the card's width and height.
  final Offset origin;

  /// Fractions of the card per second, upward.
  final Offset velocity;

  /// Radians per second.
  final double spin;
  final Color colour;

  /// Logical pixels.
  final double size;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.t, required this.particles});

  /// 0 → 1 of [yearReviewConfetti].
  final double t;
  final List<_Particle> particles;

  /// Downward acceleration, in card-heights per second².
  static const double _gravity = 1.4;

  /// Everything is gone by here: the last three tenths fade out.
  static const double _fadeFrom = 0.7;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final seconds = yearReviewConfetti.inMilliseconds / 1000 * t;
    final fade = t < _fadeFrom ? 1.0 : 1 - (t - _fadeFrom) / (1 - _fadeFrom);
    final paint = Paint();

    for (final particle in particles) {
      final dx = particle.velocity.dx * seconds;
      final dy =
          particle.velocity.dy * seconds + 0.5 * _gravity * seconds * seconds;
      final centre = Offset(
        (particle.origin.dx + dx) * size.width,
        (particle.origin.dy + dy) * size.height,
      );
      // Long gone: skip rather than composite an invisible glyph.
      if (centre.dy < -size.height * 0.2 || centre.dy > size.height * 1.2) {
        continue;
      }
      if (centre.dx < -size.width * 0.2 || centre.dx > size.width * 1.2) {
        continue;
      }

      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(particle.spin * seconds);
      paint.color = particle.colour.withValues(alpha: 0.9 * fade);
      if (particle.round) {
        canvas.drawCircle(Offset.zero, particle.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: particle.size * 1.4,
            height: particle.size,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.t != t || !identical(old.particles, particles);
}

/// The year, as four digits dropping in one after another.
///
/// Deliberately not a count-up: 2025 → 2026 is a one-unit change nobody watches,
/// while four digits landing in sequence is the first thing that says "this is
/// a story".
class _YearDigits extends StatelessWidget {
  const _YearDigits({
    required this.year,
    required this.controller,
    required this.style,
  });

  final int year;
  final Animation<double> controller;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final digits = year.toString().split('');
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < digits.length; i++) _digit(digits[i], i),
        ],
      ),
    );
  }

  Widget _digit(String digit, int index) {
    final start = (index * 0.06).clamp(0.0, 0.8);
    final t = _staggered(controller, start, start + 0.35, Curves.easeOutBack);
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: FractionalTranslation(
        translation: Offset(0, -0.8 * (1 - t)),
        child: Text(digit, style: style),
      ),
    );
  }
}

/// A big headline number with its caption underneath.
class _Headline extends StatelessWidget {
  const _Headline({
    required this.value,
    required this.label,
    required this.controller,
    required this.palette,
    this.decimals = 0,
  });

  final double value;
  final String label;
  final Animation<double> controller;
  final _Palette palette;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        _BigNumber(
          value: value,
          decimals: decimals,
          controller: controller,
          style: textTheme.displayMedium?.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
        ),
      ],
    );
  }
}

/// A small label/value pair, for the rows under a headline.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedInk),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.titleSmall?.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The card's title, in the same place on every card.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text, {required this.palette});

  final String text;
  final _Palette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall
          ?.copyWith(color: palette.ink),
    ),
  );
}

/// The friendly "nothing here yet" copy, on the cards that can be empty.
class _CardEmpty extends StatelessWidget {
  const _CardEmpty(this.text, {required this.palette});

  final String text;
  final _Palette palette;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: palette.mutedInk),
  );
}

/// Card 1: the year, and the promise that the numbers stayed here.
class _IntroCard extends _CardShell {
  const _IntroCard({
    required this.review,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final YearReview review;

  @override
  State<_IntroCard> createState() => _IntroCardState();
}

class _IntroCardState extends _CardShellState<_IntroCard> {
  final GlobalKey<_ConfettiState> _confetti = GlobalKey<_ConfettiState>();

  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.intro);

  @override
  void onEntranceCue() {
    // The last digit lands at 0.53 of the clock (digit three starts at 0.18 and
    // takes 0.35), and the burst is the punctuation on that landing.
    cueAt(0.53, 'confetti', () {
      _confetti.currentState?.burst();
      HapticFeedback.lightImpact();
    });
  }

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _YearDigits(
          year: widget.review.year,
          controller: entrance,
          style: textTheme.displayLarge?.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Reveal(
          index: 3,
          animation: entrance,
          child: Text(
            l10n.yearReviewIntroHeadline(widget.review.year),
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(color: palette.ink),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Reveal(
          index: 5,
          animation: entrance,
          child: Text(
            l10n.yearReviewIntroBody,
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(color: palette.ink),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Reveal(
          index: 6,
          animation: entrance,
          child: Text(
            l10n.yearReviewTapHint,
            style: textTheme.labelMedium?.copyWith(color: palette.mutedInk),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _Reveal(
          index: 7,
          animation: entrance,
          child: Text(
            l10n.yearReviewPrivacyNote,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: palette.mutedInk),
          ),
        ),
      ],
    );
  }

  @override
  Widget overlay(BuildContext context, _Palette palette) => _Confetti(
    key: _confetti,
    origin: Alignment.center,
    palette: palette,
    seed: widget.review.year,
    animate: widget.animate,
  );
}

/// Card 2: opens, active days, time in the app, when they opened it, and the
/// screen they came back to.
class _UsageCard extends _CardShell {
  const _UsageCard({
    required this.usage,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final UsageSummary? usage;

  @override
  State<_UsageCard> createState() => _UsageCardState();
}

class _UsageCardState extends _CardShellState<_UsageCard> {
  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.usage);

  @override
  void onEntranceCue() {
    // The opens number lands at 0.6 (its count-up runs 0 → 0.6): one cue for
    // the card's one headline number.
    cueAt(0.6, 'count', HapticFeedback.lightImpact);
  }

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final summary = widget.usage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewUsageTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewUsageEmpty, palette: palette),
          )
        else if (summary.isEmpty)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(
              l10n.yearReviewUsageEmptyDate(
                MaterialLocalizations.of(context)
                    .formatShortMonthDay(summary.recordingSince),
              ),
              palette: palette,
            ),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: _Headline(
              value: summary.opens.toDouble(),
              label: l10n.yearReviewUsageOpens,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _Reveal(
            index: 3,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewUsageActiveDays,
              value: l10n.yearReviewDays(summary.activeDays),
              palette: palette,
            ),
          ),
          _Reveal(
            index: 4,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewUsageMinutes,
              value: l10n.yearReviewMinutes(summary.foregroundMinutes),
              palette: palette,
            ),
          ),
          _Reveal(
            index: 5,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewUsageBusiestHour,
              value: l10n.yearReviewUsageHour(summary.busiestHour),
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _Reveal(
            index: 6,
            animation: entrance,
            child: _HourHistogram(
              hours: summary.hours,
              busiestHour: summary.busiestHour,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_topScreenLabel(l10n, summary.screens) case final screen?)
            _Reveal(
              index: 8,
              animation: entrance,
              child: _Stat(
                label: l10n.yearReviewUsageTopScreen,
                value: screen,
                palette: palette,
              ),
            ),
        ],
      ],
    );
  }
}

/// The most visited screen that has a name a user would understand.
///
/// The history stores route names because that is all a route is; the shell's
/// five tabs have labels in [AppLocalizations], and a deeper route usually
/// does not. A route without a label is skipped rather than printed —
/// `bugTracker` is an identifier, and showing it to a user is a bug, not a
/// statistic. Null when none of them has a label, and the row is then hidden.
String? _topScreenLabel(AppLocalizations l10n, List<String> screens) {
  for (final route in screens) {
    final label = _routeLabel(l10n, route);
    if (label != null) return label;
  }
  return null;
}

/// A route name as a screen the user would recognise, or null when this build
/// has no words for it.
String? _routeLabel(AppLocalizations l10n, String route) => switch (route) {
  'home' => l10n.navHome,
  'events' => l10n.navEvents,
  'map' => l10n.mapOverlaySectionMap,
  'data' => l10n.navData,
  'more' => l10n.navMore,
  'earthquake' => l10n.navEarthquake,
  _ => null,
};

/// 24 bars growing left to right, the busiest one in full ink.
class _HourHistogram extends StatelessWidget {
  const _HourHistogram({
    required this.hours,
    required this.busiestHour,
    required this.controller,
    required this.palette,
  });

  final List<int> hours;
  final int busiestHour;
  final Animation<double> controller;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    var max = 0;
    for (final count in hours) {
      if (count > max) max = count;
    }
    // Half the entrance is spent on the rows above; the bars then sweep across
    // in the second half.
    const start = 0.35;
    const sweep = 0.55;

    return SizedBox(
      height: AppSpacing.xxl * 2,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var hour = 0; hour < hours.length; hour++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs / 4,
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: _barHeight(
                      hour,
                      max,
                      hours.length,
                      start,
                      sweep,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: hour == busiestHour
                            ? palette.ink
                            : palette.ink.withValues(alpha: 0.4),
                        borderRadius: AppRadius.small,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A bar's height, grown from zero on its own slice of the sweep.
  double _barHeight(int hour, int max, int count, double start, double sweep) {
    final target = max == 0 ? 0.04 : (hours[hour] / max).clamp(0.04, 1.0);
    final offset = count <= 1 ? 0.0 : sweep * hour / (count - 1);
    final grown = _staggered(controller, start + offset, start + offset + 0.25);
    return (target * grown).clamp(0.0, 1.0);
  }
}

/// Card 3: how far the device went, how widely, and how far out in each
/// direction.
class _TrackCard extends _CardShell {
  const _TrackCard({
    required this.track,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final TrackSummary? track;

  @override
  State<_TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends _CardShellState<_TrackCard> {
  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.track);

  @override
  void onEntranceCue() => cueAt(0.6, 'count', HapticFeedback.lightImpact);

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final summary = widget.track;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewTrackTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewTrackEmpty, palette: palette),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: _Headline(
              value: summary.totalKm,
              decimals: 1,
              label: l10n.yearReviewTrackKmLabel,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 3,
            animation: entrance,
            child: _DistanceRing(
              km: summary.totalKm,
              controller: entrance,
              palette: palette,
              label: (summary.totalKm / taiwanLoopKm).toStringAsFixed(1),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Reveal(
            index: 4,
            animation: entrance,
            child: Text(
              l10n.yearReviewTrackLoop(
                (summary.totalKm / taiwanLoopKm).toStringAsFixed(1),
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: palette.ink),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 5,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewTrackPlaces,
              value: l10n.yearReviewPlaces(summary.distinctPlaces),
              palette: palette,
            ),
          ),
          _Reveal(
            index: 6,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewTrackFixes,
              value: l10n.yearReviewFixes(summary.fixCount),
              palette: palette,
            ),
          ),
          _Reveal(
            index: 7,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewTrackBusiestMonth,
              value: l10n.yearReviewTrackMonth(summary.busiestMonth),
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final (label, point) in [
            (l10n.yearReviewTrackNorth, summary.northernmost),
            (l10n.yearReviewTrackSouth, summary.southernmost),
            (l10n.yearReviewTrackEast, summary.easternmost),
            (l10n.yearReviewTrackWest, summary.westernmost),
          ])
            if (point != null)
              _Reveal(
                index: 9,
                animation: entrance,
                child: _Stat(
                  label: label,
                  value: l10n.yearReviewCoordinate(
                    point.latitude.toStringAsFixed(2),
                    point.longitude.toStringAsFixed(2),
                  ),
                  palette: palette,
                ),
              ),
        ],
      ],
    );
  }
}

/// The lap ring: an arc that fills to the year's fraction of one lap.
///
/// `totalKm / 1200` is the number that means something here — the distance is
/// on the card already, and one lap is the unit people compare a year of
/// driving with. Past a full lap the arc shows the remainder and the number in
/// the middle carries the whole part, because a ring cannot fill twice.
class _DistanceRing extends StatelessWidget {
  const _DistanceRing({
    required this.km,
    required this.controller,
    required this.palette,
    required this.label,
  });

  final double km;
  final Animation<double> controller;
  final _Palette palette;

  /// The lap count, already formatted, shown in the middle.
  final String label;

  static const double _size = AppSpacing.xxl * 5;
  static const double _stroke = 8;

  @override
  Widget build(BuildContext context) {
    final laps = km / taiwanLoopKm;
    return SizedBox(
      width: _size,
      height: _size,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final drawn =
              laps.clamp(0.0, 1.0) *
              _staggered(controller, 0.1, 0.95, Curves.easeOutCubic);
          return CustomPaint(
            painter: _RingPainter(
              progress: drawn,
              color: palette.ink,
              track: palette.ink.withValues(alpha: 0.18),
            ),
            child: Center(
              child: Text(
                label,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: palette.ink, fontWeight: FontWeight.w700),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  /// 0 → 1 of a full circle, already partially animated.
  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _DistanceRing._stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _DistanceRing._stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, stroke..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      stroke..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// The map's box: Taiwan without Kinmen and Matsu.
///
/// 119.3–122.1 E, 21.8–25.4 N, projected equirectangularly with longitude
/// scaled by cos(23.7°) — the island's mid-latitude, which keeps it from
/// looking two-thirds too wide. A township outside the box is not drawn: the
/// offshore islands would shrink the main island to a stamp.
const double _taiwanMapMinLng = 119.3;
const double _taiwanMapMaxLng = 122.1;
const double _taiwanMapMinLat = 21.8;
const double _taiwanMapMaxLat = 25.4;
const double _taiwanMapCosLat = 0.9156;

/// The shortest step, squared and in unit-box units, kept when the township
/// outlines are built. The map is a few hundred pixels tall, so 0.0015 is about
/// half a pixel: the vertices dropped below it are invisible, and there are
/// ~350k of them to turn into paths on the UI isolate when the card arrives.
const double _taiwanMapMinStepSq = 0.0015 * 0.0015;

/// The box's own proportions, so the map is never stretched.
const double _taiwanMapAspect =
    (_taiwanMapMaxLng - _taiwanMapMinLng) *
    _taiwanMapCosLat /
    (_taiwanMapMaxLat - _taiwanMapMinLat);

/// Card 4: the townships the year was spent in, lit up on a map of Taiwan.
class _PlacesCard extends _CardShell {
  const _PlacesCard({
    required this.places,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final PlacesSummary? places;

  @override
  State<_PlacesCard> createState() => _PlacesCardState();
}

class _PlacesCardState extends _CardShellState<_PlacesCard> {
  @override
  void onEntranceCue() => cueAt(0.6, 'count', HapticFeedback.lightImpact);

  /// Every township outline, in the unit box — built once for the life of this
  /// card, never per frame. 367 polygons is ~350k vertices: rebuilding them on
  /// every tick of the entrance would cost more than the whole animation.
  late final Future<Map<String, List<Path>>?> _paths = _buildTownPaths(
    context.read<Future<TownBoundaries>>(),
  );

  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.places);

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = widget.places;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewPlacesTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewPlacesEmpty, palette: palette),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.45,
              ),
              child: AspectRatio(
                aspectRatio: _taiwanMapAspect,
                child: _PlacesMap(
                  paths: _paths,
                  visited: _rankedCodes(summary),
                  progress: entrance,
                  ink: palette.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 3,
            animation: entrance,
            child: _Headline(
              value: summary.townCount.toDouble(),
              label: l10n.yearReviewPlacesTowns,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _Reveal(
            index: 6,
            animation: entrance,
            child: Text(
              l10n.yearReviewPlacesTopTitle,
              style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
            ),
          ),
          for (var rank = 0; rank < summary.top.length; rank++)
            _Reveal(
              index: 7 + rank,
              animation: entrance,
              child: _PlaceRow(
                rank: rank + 1,
                stay: summary.top[rank],
                palette: palette,
              ),
            ),
          if (summary.overnightTown case final town?)
            _Reveal(
              index: 13,
              animation: entrance,
              child: _Stat(
                label: l10n.yearReviewPlacesOvernight,
                value: town,
                palette: palette,
              ),
            ),
        ],
      ],
    );
  }

  /// The visited townships in the order the map lights them up: the top five by
  /// rank, then the rest by code — stable, so two openings of the card draw the
  /// same animation.
  static List<String> _rankedCodes(PlacesSummary summary) {
    final ranked = <String>[];
    for (final stay in summary.top) {
      if (!ranked.contains(stay.townCode)) ranked.add(stay.townCode);
    }
    final rest =
        summary.visitedTownCodes
            .where((code) => !ranked.contains(code))
            .toList()
          ..sort();
    return [...ranked, ...rest];
  }
}

/// Projects every township into the map's unit box, once.
Future<Map<String, List<Path>>?> _buildTownPaths(
  Future<TownBoundaries> table,
) async {
  try {
    final boundaries = await table;
    final spanX = (_taiwanMapMaxLng - _taiwanMapMinLng) * _taiwanMapCosLat;
    const spanY = _taiwanMapMaxLat - _taiwanMapMinLat;
    final paths = <String, List<Path>>{};

    for (final code in boundaries.codes) {
      final bounds = boundaries.boundsFor(code);
      if (bounds == null) continue;
      // Off the box entirely (the islands, the far south of the strait).
      if (bounds[2] < _taiwanMapMinLng ||
          bounds[0] > _taiwanMapMaxLng ||
          bounds[3] < _taiwanMapMinLat ||
          bounds[1] > _taiwanMapMaxLat) {
        continue;
      }
      final polygons = boundaries.polygonsFor(code);
      if (polygons == null) continue;

      final built = <Path>[];
      for (final polygon in polygons) {
        // Even-odd, so a hole ring (a county around the city it encloses)
        // stays a hole whichever way the source wound it.
        final path = Path()..fillType = PathFillType.evenOdd;
        var started = false;
        for (final ring in polygon) {
          if (ring.length < 6) continue;
          var lastX = 0.0, lastY = 0.0;
          for (var i = 0; i + 1 < ring.length; i += 2) {
            final x = (ring[i] - _taiwanMapMinLng) * _taiwanMapCosLat / spanX;
            final y = (_taiwanMapMaxLat - ring[i + 1]) / spanY;
            final last = i + 2 >= ring.length;
            if (i == 0) {
              path.moveTo(x, y);
              started = true;
            } else if (last ||
                (x - lastX) * (x - lastX) + (y - lastY) * (y - lastY) >=
                    _taiwanMapMinStepSq) {
              path.lineTo(x, y);
            } else {
              continue;
            }
            lastX = x;
            lastY = y;
          }
          path.close();
        }
        if (started) built.add(path);
      }
      if (built.isNotEmpty) paths[code] = built;
    }
    return paths;
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'building the township outlines');
    return null;
  }
}

/// Projects Taiwan's county outlines into the map's unit box, once.
///
/// The bundled boundary data is per township; a county is the union of its
/// townships. Rather than a geometry library (or `Path.combine`, which fails
/// on some of these many-vertex polygons), this cancels every edge shared by
/// two townships of the same county: what remains is the county's outer
/// border and its holes, which are chained back into closed rings.
Future<Map<String, List<Path>>?> _buildCountyPaths(
  Future<TownBoundaries> table,
  TownDirectory directory,
) async {
  try {
    final boundaries = await table;
    const vertexScale = 1000000;
    int vertexOf(double lng, double lat) =>
        (lng * 1e4).round() * vertexScale + (lat * 1e4).round();

    // Per county, how many times each undirected edge appears.
    final counts = <String, Map<(int, int), int>>{};
    for (final code in boundaries.codes) {
      final bounds = boundaries.boundsFor(code);
      if (bounds == null) continue;
      // Off the box entirely (the islands, the far south of the strait).
      if (bounds[2] < _taiwanMapMinLng ||
          bounds[0] > _taiwanMapMaxLng ||
          bounds[3] < _taiwanMapMinLat ||
          bounds[1] > _taiwanMapMaxLat) {
        continue;
      }
      final county = directory.byCode(code)?.cityName;
      if (county == null) continue;
      final polygons = boundaries.polygonsFor(code);
      if (polygons == null) continue;
      final edges = counts.putIfAbsent(county, () => {});
      for (final polygon in polygons) {
        for (final ring in polygon) {
          final points = ring.length ~/ 2;
          if (points < 3) continue;
          var previous = vertexOf(ring[0], ring[1]);
          for (var i = 1; i <= points; i++) {
            final k = (i % points) * 2;
            final next = vertexOf(ring[k], ring[k + 1]);
            if (next == previous) continue;
            final edge = previous <= next ? (previous, next) : (next, previous);
            edges[edge] = (edges[edge] ?? 0) + 1;
            previous = next;
          }
        }
      }
    }

    final spanX = (_taiwanMapMaxLng - _taiwanMapMinLng) * _taiwanMapCosLat;
    const spanY = _taiwanMapMaxLat - _taiwanMapMinLat;
    final paths = <String, List<Path>>{};
    for (final entry in counts.entries) {
      // An edge left with an odd count had no neighbour to cancel it: it is
      // on the county's border.
      final remaining = [
        for (final edge in entry.value.entries)
          if (edge.value.isOdd) edge.key,
      ];
      if (remaining.isEmpty) continue;
      final incident = <int, List<int>>{};
      for (var i = 0; i < remaining.length; i++) {
        final (a, b) = remaining[i];
        (incident[a] ??= []).add(i);
        (incident[b] ??= []).add(i);
      }
      final used = List<bool>.filled(remaining.length, false);
      final countyPaths = <Path>[];
      for (var start = 0; start < remaining.length; start++) {
        if (used[start]) continue;
        used[start] = true;
        final (a, b) = remaining[start];
        // Each chain is built into its own path, so a ring that is too small
        // to read as a shape can be dropped instead of stroked as a dot.
        final chainPath = Path()..fillType = PathFillType.evenOdd;
        var lastX = 0.0, lastY = 0.0;
        var minX = 0.0, maxX = 0.0, minY = 0.0, maxY = 0.0;
        void addVertex(int vertex, {required bool first}) {
          final lng = (vertex ~/ vertexScale) / 1e4;
          final lat = (vertex % vertexScale) / 1e4;
          final x = (lng - _taiwanMapMinLng) * _taiwanMapCosLat / spanX;
          final y = (_taiwanMapMaxLat - lat) / spanY;
          if (first) {
            chainPath.moveTo(x, y);
            lastX = x;
            lastY = y;
            minX = maxX = x;
            minY = maxY = y;
            return;
          }
          // The same half-pixel decimation the township outlines use: a
          // segment shorter than a pixel strokes as a dot, not a line.
          if ((x - lastX) * (x - lastX) + (y - lastY) * (y - lastY) <
              _taiwanMapMinStepSq) {
            return;
          }
          chainPath.lineTo(x, y);
          lastX = x;
          lastY = y;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }

        var current = b;
        addVertex(a, first: true);
        addVertex(current, first: false);
        while (current != a) {
          final candidates = incident[current];
          if (candidates == null) break;
          var nextEdge = -1;
          for (final id in candidates) {
            if (!used[id]) {
              nextEdge = id;
              break;
            }
          }
          if (nextEdge < 0) break;
          used[nextEdge] = true;
          final (u, v) = remaining[nextEdge];
          current = u == current ? v : u;
          addVertex(current, first: false);
        }
        chainPath.close();
        // A ring that fits in a few pixels is an enclave or a hole: at map
        // scale it strokes as a dot, so it is left out. County borders and
        // real islands are far larger than this.
        if (maxX - minX < 0.01 && maxY - minY < 0.01) continue;
        countyPaths.add(chainPath);
      }
      if (countyPaths.isNotEmpty) {
        paths[entry.key] = countyPaths;
      }
    }
    return paths;
  } catch (error, stackTrace) {
    Log.handle(error, stackTrace, 'building the county outlines');
    return null;
  }
}

/// The map itself: outlines, then the visited townships lighting up.
class _PlacesMap extends StatelessWidget {
  const _PlacesMap({
    required this.paths,
    required this.visited,
    required this.progress,
    required this.ink,
  });

  final Future<Map<String, List<Path>>?> paths;

  /// Visited codes in lighting-up order.
  final List<String> visited;
  final Animation<double> progress;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<Path>>?>(
      future: paths,
      builder: (context, snapshot) {
        final map = snapshot.data;
        if (map == null) return const SizedBox.shrink();
        final rank = {for (var i = 0; i < visited.length; i++) visited[i]: i};
        return Stack(
          fit: StackFit.expand,
          children: [
            // The outlines never change, so they live in their own layer: the
            // fills above repaint for the whole entrance, and re-rasterising
            // 350k vertices sixty times a second is exactly what a
            // RepaintBoundary exists to stop.
            RepaintBoundary(
              child: CustomPaint(
                painter: _TaiwanOutlinePainter(towns: map, ink: ink),
                child: const SizedBox.expand(),
              ),
            ),
            AnimatedBuilder(
              animation: progress,
              builder: (context, _) => CustomPaint(
                painter: _TaiwanFillPainter(
                  paths: map,
                  visitedRank: rank,
                  visitedCount: visited.length,
                  progress: progress.value,
                  ink: ink,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The coastline every township shares: thin, unfilled, drawn once.
class _TaiwanOutlinePainter extends CustomPainter {
  const _TaiwanOutlinePainter({required this.towns, required this.ink});

  final Map<String, List<Path>> towns;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width, size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      // Paths are in the unit box, so a stroke divides by the width to come
      // out the same on screen.
      ..strokeWidth = 0.9 / size.width
      ..color = ink.withValues(alpha: 0.25);
    for (final paths in towns.values) {
      for (final path in paths) {
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TaiwanOutlinePainter old) =>
      old.ink != ink || !identical(old.towns, towns);
}

/// Draws the visited townships filling in, in dwell order.
class _TaiwanFillPainter extends CustomPainter {
  const _TaiwanFillPainter({
    required this.paths,
    required this.visitedRank,
    required this.visitedCount,
    required this.progress,
    required this.ink,
  });

  final Map<String, List<Path>> paths;

  /// Visited township code → its place in the lighting-up order.
  final Map<String, int> visitedRank;
  final int visitedCount;

  /// The card's entrance, 0 → 1.
  final double progress;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width, size.height);

    final fill = Paint()..style = PaintingStyle.fill;
    // Only the townships that have started lighting up are touched here; the
    // rest are the outline layer's business, and stay cached.
    for (final entry in paths.entries) {
      final rank = visitedRank[entry.key];
      if (rank == null) continue;
      final alpha = _alphaFor(rank);
      if (alpha <= 0) continue;
      fill.color = ink.withValues(alpha: 0.85 * alpha);
      for (final path in entry.value) {
        canvas.drawPath(path, fill);
      }
    }
    canvas.restore();
  }

  /// 0 → 1 for one township, on its own short slice of [Interval(0.15, 0.85)].
  double _alphaFor(int rank) {
    if (visitedCount <= 0) return 0;
    final span = math.min(0.10, 0.70 / visitedCount);
    final start = 0.15 + (rank / visitedCount) * (0.70 - span);
    return ((progress - start) / span).clamp(0.0, 1.0);
  }

  @override
  bool shouldRepaint(_TaiwanFillPainter old) =>
      old.progress != progress ||
      old.ink != ink ||
      old.visitedCount != visitedCount ||
      !identical(old.paths, paths);
}

/// Taiwan's counties in the colour of the strongest intensity each felt, with
/// the year's magnitude-4+ epicentres crossed over them, oldest first.
class _QuakeMap extends StatelessWidget {
  const _QuakeMap({
    super.key,
    required this.paths,
    required this.intensities,
    required this.points,
    required this.progress,
    required this.ink,
  });

  final Future<Map<String, List<Path>>?> paths;

  /// County name → the strongest intensity it felt. Empty leaves the map
  /// uncoloured.
  final Map<String, int> intensities;
  final List<NationwideQuakePoint> points;
  final Animation<double> progress;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<Path>>?>(
      future: paths,
      builder: (context, snapshot) {
        final map = snapshot.data;
        if (map == null) return const SizedBox.shrink();
        // Sorted here, once, rather than on every frame of the entrance.
        final paintOrder = [for (var i = 0; i < points.length; i++) i]
          ..sort((a, b) => points[a].intensity.compareTo(points[b].intensity));
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _TaiwanOutlinePainter(towns: map, ink: ink),
                child: const SizedBox.expand(),
              ),
            ),
            FadeTransition(
              opacity: progress.drive(
                CurveTween(curve: const Interval(0.1, 0.45)),
              ),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CountyIntensityPainter(
                    counties: map,
                    intensities: intensities,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: progress,
              builder: (context, _) => CustomPaint(
                painter: _EpicentrePainter(
                  points: points,
                  paintOrder: paintOrder,
                  progress: progress.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Fills each county with the colour of the strongest intensity it felt, with
/// dark borders so that neighbours of one colour still read as two counties.
class _CountyIntensityPainter extends CustomPainter {
  const _CountyIntensityPainter({
    required this.counties,
    required this.intensities,
  });

  final Map<String, List<Path>> counties;
  final Map<String, int> intensities;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    // Yilan reaches past the map's box, to islets beside the card's edge.
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width, size.height);
    for (final entry in counties.entries) {
      final level = intensities[entry.key];
      if (level == null) continue;
      // One path for all the rings: a county around a city has that city as a
      // hole, and filling the rings one by one would paint over it.
      final shape = Path()..fillType = PathFillType.evenOdd;
      for (final ring in entry.value) {
        shape.addPath(ring, Offset.zero);
      }
      canvas.drawPath(shape, Paint()..color = IntensityColors.discrete(level));
    }
    // After every fill, or the next county's would cover half of each line.
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 / size.width
      ..color = Colors.black54;
    for (final entry in counties.entries) {
      if (!intensities.containsKey(entry.key)) continue;
      for (final ring in entry.value) {
        canvas.drawPath(ring, border);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CountyIntensityPainter old) =>
      !identical(old.counties, counties) ||
      !mapEquals(old.intensities, intensities);
}

/// Draws one cross per epicentre, larger and recoloured the stronger it was,
/// appearing in time order across the entrance.
class _EpicentrePainter extends CustomPainter {
  const _EpicentrePainter({
    required this.points,
    required this.paintOrder,
    required this.progress,
  });

  final List<NationwideQuakePoint> points;

  /// Indices into [points], weakest first, so a strong quake's cross is never
  /// under a weak one's.
  final List<int> paintOrder;

  /// The card's entrance, 0 → 1.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || points.isEmpty) return;
    const spanX = (_taiwanMapMaxLng - _taiwanMapMinLng) * _taiwanMapCosLat;
    const spanY = _taiwanMapMaxLat - _taiwanMapMinLat;
    final casing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.black87;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final i in paintOrder) {
      final point = points[i];
      final alpha = _alphaFor(i);
      if (alpha <= 0) continue;
      final x =
          (point.longitude - _taiwanMapMinLng) *
          _taiwanMapCosLat /
          spanX *
          size.width;
      final y = (_taiwanMapMaxLat - point.latitude) / spanY * size.height;
      if (x < 0 || x > size.width || y < 0 || y > size.height) continue;
      // Half the cross's width: 2 at intensity 1, 10 at 7.
      final arm = (1.0 + point.intensity) * (0.5 + 0.5 * alpha);
      final width = 1.0 + point.intensity * 0.2;
      final cross = Path()
        ..moveTo(x - arm, y - arm)
        ..lineTo(x + arm, y + arm)
        ..moveTo(x + arm, y - arm)
        ..lineTo(x - arm, y + arm);
      // The dark edge keeps a cross readable on a county of its own colour.
      canvas.drawPath(cross, casing..strokeWidth = width + 1.6);
      canvas.drawPath(
        cross,
        stroke
          ..strokeWidth = width
          ..color = IntensityColors.discrete(point.intensity),
      );
    }
  }

  /// 0 → 1 for one point, on its own short slice of the entrance. Many points
  /// make each slice shorter so the whole year still finishes inside the
  /// card's clock, rather than the last ones waiting for another card.
  double _alphaFor(int rank) {
    final span = math.min(0.10, 0.65 / points.length);
    final start = 0.10 + (rank / points.length) * (0.75 - span);
    return ((progress - start) / span).clamp(0.0, 1.0);
  }

  @override
  bool shouldRepaint(_EpicentrePainter old) =>
      old.progress != progress || !identical(old.points, points);
}

/// One line of the top-five list: rank, township, hours.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.rank,
    required this.stay,
    required this.palette,
  });

  final int rank;
  final PlaceStay stay;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: AppSpacing.xl,
            height: AppSpacing.xl,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.ink.withValues(alpha: 0.16),
            ),
            child: Text(
              '$rank',
              style: textTheme.labelMedium?.copyWith(color: palette.ink),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.yearReviewPlacesRow(stay.townName, stay.cityName),
              style: textTheme.bodyMedium?.copyWith(color: palette.ink),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            l10n.yearReviewPlacesHours(stay.hours.toStringAsFixed(1)),
            style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
          ),
        ],
      ),
    );
  }
}

/// Card 5: the weather at the user's own location, day by day.
class _WeatherCard extends _CardShell {
  const _WeatherCard({
    required this.weather,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final WeatherYearSummary? weather;

  @override
  State<_WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends _CardShellState<_WeatherCard> {
  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.weather);

  @override
  void onEntranceCue() {
    // The wettest hour is this card's headline number; a year that recorded
    // rain but no temperature has no count-up to punctuate.
    final weather = widget.weather;
    if (weather == null || weather.isEmpty || weather.wettest == null) return;
    cueAt(0.6, 'count', HapticFeedback.lightImpact);
  }

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = widget.weather;
    final coldest = summary?.coldest;
    final hottest = summary?.hottest;
    final wettest = summary?.wettest;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewWeatherTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewWeatherEmpty, palette: palette),
          )
        else if (summary.isEmpty)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(
              l10n.yearReviewWeatherEmptyDate(
                MaterialLocalizations.of(context)
                    .formatShortMonthDay(summary.recordingSince),
              ),
              palette: palette,
            ),
          )
        else ...[
          if (coldest != null && hottest != null)
            _Reveal(
              index: 1,
              animation: entrance,
              child: _TemperatureRange(
                coldest: coldest,
                hottest: hottest,
                controller: entrance,
                palette: palette,
              ),
            ),
          if (wettest != null) ...[
            SizedBox(height: AppSpacing.lg),
            _Reveal(
              index: 5,
              animation: entrance,
              child: _Headline(
                value: wettest.value,
                decimals: 1,
                label: l10n.yearReviewWeatherWettest,
                controller: entrance,
                palette: palette,
              ),
            ),
            _Reveal(
              index: 7,
              animation: entrance,
              child: Text(
                _dayAndTown(context, wettest),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: palette.mutedInk),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 8,
            animation: entrance,
            child: _Stat(
              label: l10n.yearReviewWeatherDays,
              value: l10n.yearReviewDays(summary.recordedDays),
              palette: palette,
            ),
          ),
        ],
      ],
    );
  }
}

/// When and where a reading was taken, on two lines: the year can hold more
/// than one township's weather.
String _dayAndTown(BuildContext context, WeatherDayValue value) => [
  MaterialLocalizations.of(context).formatShortMonthDay(value.day),
  ?value.town,
].join('\n');

/// The year's temperature span, growing out from the middle.
///
/// A bar from the coldest to the hottest reading is the one shape that makes
/// the number mean something: the two ends count up on the card's clock, and
/// the bar between them grows outward from its centre so the eye follows it.
class _TemperatureRange extends StatelessWidget {
  const _TemperatureRange({
    required this.coldest,
    required this.hottest,
    required this.controller,
    required this.palette,
  });

  final WeatherDayValue coldest;
  final WeatherDayValue hottest;
  final Animation<double> controller;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _TemperatureEnd(
                label: l10n.yearReviewWeatherColdest,
                value: coldest,
                controller: controller,
                palette: palette,
                alignment: CrossAxisAlignment.start,
              ),
            ),
            Expanded(
              child: _TemperatureEnd(
                label: l10n.yearReviewWeatherHottest,
                value: hottest,
                controller: controller,
                palette: palette,
                alignment: CrossAxisAlignment.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: AppSpacing.md,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final grown = _staggered(controller, 0.15, 0.8).clamp(0.0, 1.0);
              return Align(
                alignment: Alignment.center,
                child: FractionallySizedBox(
                  widthFactor: grown,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.small,
                      gradient: LinearGradient(
                        colors: [
                          palette.ink.withValues(alpha: 0.35),
                          palette.ink,
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One end of the temperature span: label, counting value, date.
class _TemperatureEnd extends StatelessWidget {
  const _TemperatureEnd({
    required this.label,
    required this.value,
    required this.controller,
    required this.palette,
    required this.alignment,
  });

  final String label;
  final WeatherDayValue value;
  final Animation<double> controller;
  final _Palette palette;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(color: palette.mutedInk),
        ),
        _BigNumber(
          value: value.value,
          decimals: 1,
          controller: controller,
          style: textTheme.headlineMedium?.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          _dayAndTown(context, value),
          textAlign: alignment == CrossAxisAlignment.end
              ? TextAlign.end
              : TextAlign.start,
          style: textTheme.bodySmall?.copyWith(color: palette.mutedInk),
        ),
      ],
    );
  }
}

/// Card 6: the earthquakes the user's city felt this year.
class _QuakeCard extends _CardShell {
  const _QuakeCard({
    required this.quakes,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final QuakeSummary? quakes;

  @override
  State<_QuakeCard> createState() => _QuakeCardState();
}

class _QuakeCardState extends _CardShellState<_QuakeCard> {
  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.quakes);

  @override
  void onEntranceCue() {
    // The felt count lands at 0.6.
    cueAt(0.6, 'count', HapticFeedback.lightImpact);

    // …and the badge's elastic pop starts at 0.2. Its weight is the intensity's
    // own: a 5⁻ or above is the strongest thing this card can say, and it says
    // it in the hand as well. No badge, no cue.
    final level = widget.quakes?.maxIntensity;
    if (level == null) return;
    cueAt(
      0.2,
      'badge',
      level >= 3 ? HapticFeedback.heavyImpact : HapticFeedback.mediumImpact,
    );
  }

  @override
  double contentShiftX() {
    if (!widget.active || !widget.animate) return 0;
    final level = widget.quakes?.maxIntensity;
    if (level == null) return 0;

    // Half a second starting where the badge pops (0.2 of the 1400 ms clock),
    // damped so it is a shake and not a slide. The amplitude follows the
    // intensity: the card is telling the user how hard it was.
    final t = Interval(0.2, 0.56).transform(entrance.value);
    if (t <= 0 || t >= 1) return 0;
    final amplitude = (4 + 2 * level).clamp(4, 18).toDouble();
    return amplitude * math.sin(t * 2 * math.pi * 6) * (1 - t);
  }

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = widget.quakes;
    final level = summary?.maxIntensity;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewQuakesTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewQuakesEmpty, palette: palette),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: _Headline(
              value: summary.feltCount.toDouble(),
              label: l10n.yearReviewQuakesFelt,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (summary.feltCount == 0)
            _Reveal(
              index: 2,
              animation: entrance,
              child: _CardEmpty(l10n.yearReviewQuakesNone, palette: palette),
            )
          else ...[
            // No badge when the city's intensity could not be established: a
            // blank is honest, and the report's nationwide maximum would be a
            // number about somewhere the user was not.
            if (level != null)
              _Reveal(
                index: 2,
                animation: entrance,
                child: Text(
                  l10n.yearReviewQuakesMaxIntensity,
                  style: textTheme.labelLarge?.copyWith(
                    color: palette.mutedInk,
                  ),
                ),
              ),
            if (level != null)
              _Reveal(
                index: 3,
                animation: entrance,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: _IntensityBadge(
                    level: level,
                    controller: entrance,
                    glow: widget.animate
                        ? widget.loop
                        : const AlwaysStoppedAnimation<double>(0),
                  ),
                ),
              ),
            if (summary.strongest case final strongest?) ...[
              const SizedBox(height: AppSpacing.lg),
              _Reveal(
                index: 5,
                animation: entrance,
                child: _Stat(
                  label: l10n.yearReviewQuakesStrongest,
                  value: strongest.location,
                  palette: palette,
                ),
              ),
              _Reveal(
                index: 6,
                animation: entrance,
                child: _Stat(
                  label: l10n.yearReviewQuakesMagnitudeLabel,
                  value: strongest.magnitude.toStringAsFixed(1),
                  palette: palette,
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 8,
            animation: entrance,
            child: Text(
              l10n.yearReviewQuakesCity(summary.city),
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: palette.mutedInk),
            ),
          ),
        ],
      ],
    );
  }
}

/// The CWA intensity badge: a pop on arrival, a slow glow while on screen.
///
/// The glow is a shadow rather than a drawn halo: a shadow is one compositor
/// pass, and this loops for as long as the card is up.
class _IntensityBadge extends StatelessWidget {
  const _IntensityBadge({
    required this.level,
    required this.controller,
    required this.glow,
  });

  final int level;
  final Animation<double> controller;
  final Animation<double> glow;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colour = IntensityColors.discrete(level);
    return AnimatedBuilder(
      animation: Listenable.merge([controller, glow]),
      builder: (context, _) {
        final pop = Curves.elasticOut.transform(
          Interval(0.2, 0.7).transform(controller.value),
        );
        final pulse = 0.5 - 0.5 * math.cos(glow.value * 2 * math.pi);
        return Transform.scale(
          scale: 0.6 + 0.4 * pop,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colour,
              borderRadius: AppRadius.medium,
              boxShadow: [
                BoxShadow(
                  color: colour.withValues(alpha: 0.25 + 0.25 * pulse),
                  blurRadius: 12 + 14 * pulse,
                  spreadRadius: 1 + 3 * pulse,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                Intensity.label(level),
                style: textTheme.headlineMedium?.copyWith(
                  color: IntensityColors.onDiscrete(level),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Card 7: the year's earthquakes, broken down by month and by intensity.
///
/// The card above says how many; this one says when and how hard. Both come
/// from the same [QuakeSummary], so the two cards can never disagree.
class _QuakeMonthsCard extends _CardShell {
  const _QuakeMonthsCard({
    required this.quakes,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final QuakeSummary? quakes;

  @override
  State<_QuakeMonthsCard> createState() => _QuakeMonthsCardState();
}

class _QuakeMonthsCardState extends _CardShellState<_QuakeMonthsCard> {
  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.quakeMonths);

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = widget.quakes;
    final distribution = summary?.distribution;
    final latest = summary?.latest;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewQuakeMonthsTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewQuakesEmpty, palette: palette),
          )
        else if (summary.feltCount == 0)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(l10n.yearReviewQuakesNone, palette: palette),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: Text(
              l10n.yearReviewQuakeMonthsByMonth,
              style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Reveal(
            index: 2,
            animation: entrance,
            child: _MonthBars(
              monthly: summary.monthly,
              controller: entrance,
              palette: palette,
            ),
          ),
          if (distribution != null && distribution.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            _Reveal(
              index: 4,
              animation: entrance,
              child: Text(
                l10n.yearReviewQuakeDistribution,
                style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (rank, level)
                    in (distribution.keys.toList()..sort()).indexed)
                  _IntensityChip(
                    level: level,
                    count: distribution[level]!,
                    controller: entrance,
                    index: rank,
                  ),
              ],
            ),
          ],
          if (latest != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _Reveal(
              index: 8,
              animation: entrance,
              child: Text(
                l10n.yearReviewQuakeLatest,
                style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _Reveal(
              index: 9,
              animation: entrance,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          latest.location,
                          style: textTheme.titleSmall?.copyWith(
                            color: palette.ink,
                          ),
                        ),
                        Text(
                          MaterialLocalizations.of(context).formatMediumDate(
                            DateTime.fromMillisecondsSinceEpoch(
                              latest.time,
                              isUtc: true,
                            ).add(const Duration(hours: 8)),
                          ),
                          style: textTheme.bodySmall?.copyWith(
                            color: palette.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (latest.intensity case final intensity?)
                    _IntensityChip(
                      level: intensity,
                      count: 0,
                      controller: entrance,
                      index: 0,
                      showCount: false,
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Card 8: the year's magnitude-4.0-or-larger earthquakes, anywhere.
///
/// The one card that needs no location and no local history: the catalogue
/// holds it for every year, so a fresh install still has a card to land on.
/// It sits after the city's own months, which it must not be confused with —
/// this counts the whole catalogue, not what one city felt.
class _NationwideQuakesCard extends _CardShell {
  const _NationwideQuakesCard({
    required this.nationwide,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final NationwideQuakeSummary? nationwide;

  @override
  State<_NationwideQuakesCard> createState() => _NationwideQuakesCardState();
}

class _NationwideQuakesCardState
    extends _CardShellState<_NationwideQuakesCard> {
  /// Taiwan's county outlines, built once for this card from the township
  /// boundaries and reused while the crosses animate over them.
  late final Future<Map<String, List<Path>>?> _paths = _buildCountyPaths(
    context.read<Future<TownBoundaries>>(),
    context.read<TownDirectory>(),
  );

  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.taiwanQuakes);

  @override
  bool get fitsScreen => true;

  @override
  void onEntranceCue() => cueAt(0.6, 'count', HapticFeedback.lightImpact);

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = widget.nationwide;
    final counties = summary?.countyIntensities ?? const <String, int>{};
    final media = MediaQuery.of(context);
    final safeHeight = media.size.height - media.padding.vertical;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Reveal(
          index: 0,
          animation: entrance,
          child: _CardTitle(l10n.yearReviewTaiwanQuakesTitle, palette: palette),
        ),
        if (summary == null)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(
              l10n.yearReviewTaiwanQuakesEmpty,
              palette: palette,
            ),
          )
        else if (summary.count == 0)
          _Reveal(
            index: 1,
            animation: entrance,
            child: _CardEmpty(
              l10n.yearReviewTaiwanQuakesNone,
              palette: palette,
            ),
          )
        else ...[
          _Reveal(
            index: 1,
            animation: entrance,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: safeHeight * 0.36),
              child: AspectRatio(
                aspectRatio: _taiwanMapAspect,
                child: _QuakeMap(
                  key: const ValueKey('yearReviewQuakeMap'),
                  paths: _paths,
                  intensities: counties,
                  points: summary.points,
                  progress: entrance,
                  ink: palette.ink,
                ),
              ),
            ),
          ),
          if (counties.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _Reveal(
              index: 2,
              animation: entrance,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final (index, level)
                      in (counties.values.toSet().toList()..sort()).indexed)
                    _IntensityChip(
                      level: level,
                      count: 0,
                      controller: entrance,
                      index: index,
                      showCount: false,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _Reveal(
              index: 2,
              animation: entrance,
              child: Text(
                l10n.yearReviewTaiwanQuakesLegend,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: palette.mutedInk),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 3,
            animation: entrance,
            child: _Headline(
              value: summary.count.toDouble(),
              label: l10n.yearReviewTaiwanQuakesCount,
              controller: entrance,
              palette: palette,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Reveal(
            index: 5,
            animation: entrance,
            child: Text(
              l10n.yearReviewTaiwanQuakesByMonth,
              style: textTheme.labelLarge?.copyWith(color: palette.mutedInk),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Reveal(
            index: 6,
            animation: entrance,
            child: _MonthBars(
              monthly: summary.monthly,
              controller: entrance,
              palette: palette,
            ),
          ),
          if (summary.strongest case final strongest?) ...[
            const SizedBox(height: AppSpacing.lg),
            _Reveal(
              index: 8,
              animation: entrance,
              child: _Stat(
                label: l10n.yearReviewQuakesStrongest,
                value: strongest.location,
                palette: palette,
              ),
            ),
            _Reveal(
              index: 9,
              animation: entrance,
              child: _Stat(
                label: l10n.yearReviewQuakesMagnitudeLabel,
                value: strongest.magnitude.toStringAsFixed(1),
                palette: palette,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _Reveal(
              index: 10,
              animation: entrance,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  Text(
                    l10n.yearReviewQuakesMaxIntensity,
                    style: textTheme.labelLarge?.copyWith(
                      color: palette.mutedInk,
                    ),
                  ),
                  _IntensityChip(
                    level: strongest.intensity,
                    count: 0,
                    controller: entrance,
                    index: 0,
                    showCount: false,
                  ),
                  Text(
                    MaterialLocalizations.of(context).formatMediumDate(
                      DateTime.fromMillisecondsSinceEpoch(
                        strongest.time,
                        isUtc: true,
                      ).add(const Duration(hours: 8)),
                    ),
                    style: textTheme.bodySmall?.copyWith(
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Twelve months of felt reports, growing left to right.
class _MonthBars extends StatelessWidget {
  const _MonthBars({
    required this.monthly,
    required this.controller,
    required this.palette,
  });

  final List<int> monthly;
  final Animation<double> controller;
  final _Palette palette;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    var max = 0;
    var busiest = 0;
    for (var month = 0; month < monthly.length; month++) {
      if (monthly[month] > max) {
        max = monthly[month];
        busiest = month;
      }
    }

    return Column(
      children: [
        SizedBox(
          height: AppSpacing.xxl * 2,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var month = 0; month < monthly.length; month++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs / 2,
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.bottomCenter,
                        heightFactor: _heightFor(month, max),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: month == busiest
                                ? palette.ink
                                : palette.ink.withValues(alpha: 0.45),
                            borderRadius: AppRadius.small,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var month = 0; month < monthly.length; month++)
              Expanded(
                child: Text(
                  l10n.yearReviewMonthNumber(month + 1),
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(
                    color: palette.mutedInk,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  double _heightFor(int month, int max) {
    final target = max == 0 ? 0.04 : (monthly[month] / max).clamp(0.04, 1.0);
    final offset = 0.55 * month / (monthly.length - 1);
    final grown = _staggered(controller, 0.1 + offset, 0.35 + offset);
    return (target * grown).clamp(0.0, 1.0);
  }
}

/// One intensity level: a CWA-coloured chip that pops in with its count.
class _IntensityChip extends StatelessWidget {
  const _IntensityChip({
    required this.level,
    required this.count,
    required this.controller,
    required this.index,
    this.showCount = true,
  });

  final int level;
  final int count;
  final Animation<double> controller;

  /// Position in the chip row, for the stagger.
  final int index;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colour = IntensityColors.discrete(level);
    final ink = IntensityColors.onDiscrete(level);
    final start = (0.35 + index * 0.06).clamp(0.0, 0.85);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final pop = _staggered(
          controller,
          start,
          start + 0.3,
          Curves.easeOutBack,
        );
        return Opacity(
          opacity: pop.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.4 + 0.6 * pop,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colour,
                borderRadius: AppRadius.small,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Intensity.label(level),
                      style: textTheme.titleSmall?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (showCount)
                      Text(
                        l10n.yearReviewCount(count),
                        style: textTheme.labelSmall?.copyWith(color: ink),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Card 8: every headline number on one card, with a share button.
class _SummaryCard extends _CardShell {
  const _SummaryCard({
    required this.review,
    required this.onSharingChanged,
    required super.active,
    required super.animate,
    required super.loop,
  });

  final YearReview review;

  /// Told when the share sheet opens and closes, so the story stops its clock
  /// while the sheet is up.
  final ValueChanged<bool> onSharingChanged;

  @override
  State<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends _CardShellState<_SummaryCard> {
  final GlobalKey _captureKey = GlobalKey();
  final GlobalKey<_ConfettiState> _confetti = GlobalKey<_ConfettiState>();
  bool _sharing = false;

  @override
  _Palette paletteOf(BuildContext context) =>
      _paletteOf(Theme.of(context).colorScheme, _CardKind.summary);

  @override
  void onEntranceCue() {
    // Halfway through the reveal, as the last row arrives: the year is over and
    // the card is complete.
    cueAt(0.5, 'confetti', () {
      _confetti.currentState?.burst();
      HapticFeedback.mediumImpact();
    });
  }

  /// Offers the drawn pictures to choose from. Returns false when there are
  /// none to offer: they are drawn in Traditional Chinese only, by a native
  /// library this build may not have.
  Future<bool> _choosePicture() async {
    final pictures = context.read<ReviewPictures?>();
    if (pictures == null ||
        Localizations.localeOf(context) != kHomeLocale ||
        reviewPictureCards(widget.review).isEmpty) {
      return false;
    }
    final renderer = (await pictures.open()).valueOrNull;
    if (renderer == null) return false;
    try {
      if (mounted) {
        await showReviewPictureSheet(
          context,
          review: widget.review,
          renderer: renderer,
        );
      }
    } finally {
      await renderer.dispose();
    }
    return true;
  }

  /// Opens the picture sheet, or where the pictures are not available,
  /// captures this card as a PNG and hands it to the platform's share sheet.
  ///
  /// Every await after the capture is guarded by `mounted`: the sheet can stay
  /// up for as long as the user likes, and the page may be gone by the time it
  /// returns.
  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final boundary = _captureKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    final box = context.findRenderObject();
    final origin = box is RenderBox
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    setState(() => _sharing = true);
    widget.onSharingChanged(true);
    try {
      if (await _choosePicture()) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = data?.buffer.asUint8List();
      if (bytes == null) {
        throw StateError('the captured card produced no PNG bytes');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: ['dpip-year-review-${widget.review.year}.png'],
          text: l10n.yearReviewShareSubject(widget.review.year),
          sharePositionOrigin: origin,
        ),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'sharing the year review');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.yearReviewShareFailed)),
      );
    } finally {
      widget.onSharingChanged(false);
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget content(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context);
    final review = widget.review;
    final usage = review.usage;
    final track = review.track;
    final places = review.places;
    final quakes = review.quakes;
    final ink = palette.ink;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The captured area carries its own background: a RepaintBoundary
        // around bare text would export a transparent PNG, which arrives in
        // every chat app as unreadable dark text on nothing. It also carries
        // the card's own start colour, so the picture looks like the card it
        // came from.
        _Reveal(
          index: 0,
          animation: entrance,
          child: RepaintBoundary(
            key: _captureKey,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: palette.start,
                borderRadius: AppRadius.large,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CardTitle(
                    l10n.yearReviewSummaryTitle(review.year),
                    palette: palette,
                  ),
                  _Stat(
                    label: l10n.yearReviewSummaryOpens,
                    value: usage == null || usage.isEmpty
                        ? l10n.yearReviewSummaryNoData
                        : l10n.yearReviewCount(usage.opens),
                    palette: palette,
                  ),
                  _Stat(
                    label: l10n.yearReviewSummaryDistance,
                    value: track == null
                        ? l10n.yearReviewSummaryNoData
                        : l10n.yearReviewTrackKm(
                            track.totalKm.toStringAsFixed(1),
                          ),
                    palette: palette,
                  ),
                  _Stat(
                    label: l10n.yearReviewSummaryQuakes,
                    value: quakes == null
                        ? l10n.yearReviewSummaryNoData
                        : l10n.yearReviewCount(quakes.feltCount),
                    palette: palette,
                  ),
                  // A count only: this card is captured and shared where the
                  // native pictures are not available. The five townships with
                  // the most time stay on the app's own places card.
                  _Stat(
                    label: l10n.yearReviewPlacesTowns,
                    value: places == null
                        ? l10n.yearReviewSummaryNoData
                        : l10n.yearReviewPlaces(places.townCount),
                    palette: palette,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Reveal(
          index: 4,
          animation: entrance,
          child: FilledButton.icon(
            onPressed: _sharing ? null : _share,
            // The card's own colours: a default primary button on a primary
            // card is invisible, and this stays inside the scheme.
            style: FilledButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: palette.start,
            ),
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.yearReviewShare),
          ),
        ),
      ],
    );
  }

  @override
  Widget overlay(BuildContext context, _Palette palette) => _Confetti(
    key: _confetti,
    origin: Alignment.topCenter,
    palette: palette,
    seed: widget.review.year + 1,
    animate: widget.animate,
  );
}
