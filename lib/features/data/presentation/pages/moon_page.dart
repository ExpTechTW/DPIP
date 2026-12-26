/// The Moon, for any moment you scrub to.
///
/// Everything is computed on the device. The position comes from
/// `core/astro/moon_ephemeris.dart` — one Meeus series, pinned against JPL
/// Horizons and the USNO — and the surface is the real Moon: NASA/GSFC's CGI
/// Moon Kit colour and elevation maps in `assets/astro/`, projected onto a
/// sphere and lit for the chosen instant by
/// `shaders/weather/moon_display.frag`.
///
/// The maps are bundled rather than fetched on purpose: this is a
/// disaster-preparedness app, and a page that needs the network to draw the
/// Moon is a page that stops working on the night it would most be looked at.
///
/// Two controls, because the Moon has two timescales. The **timeline** steps
/// two hours — the resolution at which the terminator visibly moves and the
/// rise/set times shift — and the **calendar** steps a month, showing the
/// whole lunation as a shape. They drive the same selection, so neither can
/// point somewhere the other cannot reach.
///
/// Rise and set are for a place, so the page says which: the current township
/// when location is available, otherwise the nearest township to a documented
/// fallback, named either way rather than silently assumed.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/astro/moon_ephemeris.dart';
import 'package:dpip/core/astro/moon_orientation.dart';
import 'package:dpip/core/astro/moon_phase.dart';
import 'package:dpip/core/astro/moon_rise_set.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/data/presentation/observer_place.dart';
import 'package:dpip/features/data/presentation/widgets/moon_calendar.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/fragment_shader_floats.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_timeline.dart';
import 'package:dpip/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';

/// Taiwan's fixed offset — the wall clock every date on this page is read in.
const Duration _taiwanOffset = Duration(hours: 8);

/// Where the timeline starts and stops, either side of today. A full lunation
/// each way, so any phase is always reachable by scrubbing alone.
const int _daysEitherSide = 31;

/// Timeline resolution. The Moon's elongation gains about half a degree an
/// hour, so two hours is roughly one degree — the coarsest step at which
/// consecutive frames still look different.
const int _stepHours = 2;

class MoonPage extends StatefulWidget {
  const MoonPage({super.key});

  @override
  State<MoonPage> createState() => _MoonPageState();
}

class _MoonPageState extends State<MoonPage> {
  /// Two-hourly frames spanning [_daysEitherSide] either side of today, built
  /// once. The page's only real state is which one is selected.
  late final List<MapFrame> _frames;
  late final int _nowIndex;

  late int _selectedIndex;

  /// The month the calendar is showing — follows the selection, but can also
  /// be paged on its own without moving it.
  late DateTime _visibleMonth;

  /// The shader instance, minted once at load. Minting it per build —
  /// `program.fragmentShader()` inside the stage — allocated a native shader
  /// object on every rebuild (each timeline scrub tick, each calendar page),
  /// and `_MoonPainter.shouldRepaint`'s identity clause then saw a new shader
  /// every time, forcing a full globe repaint per rebuild and leaving the old
  /// instance to the GC.
  ui.FragmentShader? _shader;
  ui.Image? _color;
  ui.Image? _height;
  Object? _loadError;

  // Numeric formats only, so no `intl` locale symbol data is needed.
  static final DateFormat _dayMonth = DateFormat('M/d');
  static final DateFormat _clock = DateFormat('HH:mm');
  static final NumberFormat _grouped = NumberFormat.decimalPattern();

  @override
  void initState() {
    super.initState();
    final now = AppTime.utc;
    final today = AppTime.taipei(now);
    // Midnight Taiwan time, [_daysEitherSide] back, as a UTC instant.
    final start = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).subtract(_taiwanOffset).subtract(const Duration(days: _daysEitherSide));
    const count = (2 * _daysEitherSide * 24) ~/ _stepHours + 1;
    _frames = [
      for (var i = 0; i < count; i++)
        MapFrame(
          id: 'moon$i',
          time: start.add(Duration(hours: i * _stepHours)),
        ),
    ];
    _nowIndex = _indexAt(now);
    _selectedIndex = _nowIndex;
    _visibleMonth = today;
    unawaited(_load());
  }

  /// The frame at or just before [utc], clamped to the range.
  int _indexAt(DateTime utc) {
    final steps =
        utc.difference(_frames.first.time).inMinutes ~/ (_stepHours * 60);
    return steps.clamp(0, _frames.length - 1);
  }

  DateTime get _selected => _frames[_selectedIndex].time;

  /// The selected instant as Taipei wall time.
  DateTime get _selectedLocal => AppTime.taipei(_selected);

  /// The two moon maps, decoded once for the app's lifetime: ~10 MB of RGBA
  /// that every open of this page used to re-decode from the bundle. Shared,
  /// so no State may dispose them.
  static Future<(ui.Image, ui.Image)>? _maps;

  static Future<(ui.Image, ui.Image)> _decodeMaps() async {
    final color = await _decode('assets/astro/moon_color_2k.jpg');
    try {
      return (color, await _decode('assets/astro/moon_height_1k.png'));
    } catch (_) {
      // The error path used to leak the first decode.
      color.dispose();
      rethrow;
    }
  }

  Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/weather/moon_display.frag',
      );
      final (color, height) = await (_maps ??= _decodeMaps());
      if (!mounted) return;
      setState(() {
        _shader = program.fragmentShader();
        _color = color;
        _height = height;
      });
    } catch (error) {
      // Evict so a reopen retries instead of caching the failure.
      _maps = null;
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  static Future<ui.Image> _decode(String key) async {
    final data = await rootBundle.load(key);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  @override
  void dispose() {
    _shader?.dispose();
    // _color/_height are views of the shared [_maps] pair — never disposed.
    super.dispose();
  }

  void _select(int index) => setState(() {
    _selectedIndex = index;
    _visibleMonth = AppTime.taipei(_frames[index].time);
  });

  /// Calendar phase per day, keyed `yyyymmdd`. The calendar's grid is
  /// `shrinkWrap`, so every one of its ~35 cells is rebuilt on every page
  /// rebuild — and every timeline scrub tick is a rebuild. Each cell asked
  /// for a fresh Meeus lunar series (`MoonEphemeris.at`, ~120 trig terms), so
  /// a scrub frame paid for a month of ephemerides to redraw glyphs whose
  /// inputs had not changed. A day's noon phase is a pure function of the
  /// day, so it is computed once. Bounded by the calendar's own reach: it
  /// can only page within the timeline's ±31 days, a few months at most.
  final Map<int, double> _dayPhase = {};

  static int _dayKey(DateTime day) =>
      day.year * 10000 + day.month * 100 + day.day;

  double _phaseOfDay(DateTime day) => _dayPhase.putIfAbsent(
    _dayKey(day),
    () => MoonPhase.angleAt(
      DateTime.utc(day.year, day.month, day.day, 12).subtract(_taiwanOffset),
    ),
  );

  /// The next full / new moon after the selection. Each is a five-pass
  /// settle over the ephemeris, and both depend only on the selected frame —
  /// but the page also rebuilds when the calendar pages a month, where the
  /// selection has not moved. Remembered for the frame they were solved for.
  int? _upcomingFor;
  late DateTime _nextFull;
  late DateTime _nextNew;

  (DateTime full, DateTime newMoon) get _upcoming {
    if (_upcomingFor != _selectedIndex) {
      _upcomingFor = _selectedIndex;
      _nextFull = MoonPhase.nextFullMoon(_selected);
      _nextNew = MoonPhase.nextNewMoon(_selected);
    }
    return (_nextFull, _nextNew);
  }

  /// The day's moonrise and moonset, remembered for the day and place it was
  /// solved for. A timeline scrub rebuilds the page for every frame the finger
  /// crosses, and the timeline's two-hour steps cross a day boundary only
  /// every twelfth one — each solve is some three hundred evaluations of the
  /// lunar series, for an answer that depends on nothing but the day and the
  /// township.
  (DateTime, double, double)? _riseSetKey;
  MoonRiseSet? _riseSet;

  MoonRiseSet _riseSetOf(DateTime day, double latitude, double longitude) {
    final key = (day, latitude, longitude);
    if (key != _riseSetKey) {
      _riseSetKey = key;
      _riseSet = MoonRiseSet.of(day, latitude: latitude, longitude: longitude);
    }
    return _riseSet!;
  }

  /// The calendar as last built, for the month and the two days it shows.
  /// Handing the same widget back is what keeps its cells out of the rebuild:
  /// a scrub crosses into another day only every twelfth tick, and the month
  /// of cells was over half of what each tick rebuilt. The theme and the
  /// language still reach it, through its own dependencies.
  (int, int, int)? _calendarKey;
  late MoonCalendar _calendar;

  MoonCalendar _calendarOf(DateTime selected) {
    final today = AppTime.utc8;
    final key = (
      _visibleMonth.year * 12 + _visibleMonth.month,
      _dayKey(selected),
      _dayKey(today),
    );
    if (key != _calendarKey) {
      _calendarKey = key;
      _calendar = MoonCalendar(
        month: _visibleMonth,
        selected: selected,
        today: today,
        firstDay: AppTime.taipei(_frames.first.time),
        lastDay: AppTime.taipei(_frames.last.time),
        onMonthChanged: (month) => setState(() => _visibleMonth = month),
        onDaySelected: _selectDay,
        phaseAt: _phaseOfDay,
      );
    }
    return _calendar;
  }

  /// Jumps to [day] (Taipei wall time) keeping the time of day, so stepping
  /// through the calendar compares like with like.
  void _selectDay(DateTime day) {
    final local = _selectedLocal;
    final target = DateTime.utc(
      day.year,
      day.month,
      day.day,
      local.hour,
    ).subtract(_taiwanOffset);
    _select(_indexAt(target));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final moon = MoonEphemeris.at(_selected);
    final phase = MoonPhase.fromEphemeris(moon);
    final libration = MoonPhase.librationOf(moon);
    final (nextFull, nextNew) = _upcoming;
    final town = observerTown(context);
    final local = _selectedLocal;
    final riseSet = town == null
        ? null
        : _riseSetOf(
            DateTime.utc(
              local.year,
              local.month,
              local.day,
            ).subtract(_taiwanOffset),
            town.lat,
            town.lng,
          );
    final orientation = town == null
        ? null
        : MoonOrientation.at(
            _selected,
            latitude: town.lat,
            longitude: town.lng,
            moon: moon,
          );
    final aboveHorizon =
        town != null &&
        riseSet != null &&
        riseSet.isCircumpolar &&
        MoonRiseSet.aboveHorizon(
          _selected,
          latitude: town.lat,
          longitude: town.lng,
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.moonTitle),
        actions: [
          // Only once the selection has left the present. Deliberately an icon:
          // the timeline already writes "now" as the label for the current
          // frame, and two different "now"s on one screen read as one thing.
          if (_selectedIndex != _nowIndex)
            IconButton(
              onPressed: () => _select(_nowIndex),
              icon: const Icon(Icons.today_outlined),
              tooltip: l10n.moonNow,
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _MoonStage(
            color: _color,
            height: _height,
            shader: _shader,
            error: _loadError,
            phase: phase,
            libration: Offset(libration.longitude, libration.latitude),
            orientation: orientation,
            title: moonPhaseName(l10n, phase.name),
            // l10n-ignore: percentage readout
            subtitle: '${(phase.brightness * 100).round()}%',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              0,
            ),
            child: MapTimeline(
              frames: _frames,
              selectedIndex: _selectedIndex,
              onSelected: _select,
              caption: l10n.moonTimelineCaption,
              itemExtent: 22,
            ),
          ),
          SectionHeader(l10n.moonSectionAppearance),
          _StatCard(
            rows: [
              (
                Icons.hourglass_bottom_outlined,
                l10n.moonAge,
                '${phase.ageInDays.toStringAsFixed(1)} ${l10n.moonDays}',
              ),
              (
                Icons.straighten_outlined,
                l10n.moonDistance,
                '${_grouped.format(phase.distanceKm.round())}'
                    ' ${l10n.moonKilometres}',
              ),
              (
                Icons.circle_outlined,
                l10n.moonApparentSize,
                // l10n-ignore: degree symbol
                '${phase.apparentDiameterDegrees.toStringAsFixed(3)}°',
              ),
            ],
          ),
          SectionHeader(
            l10n.moonSectionRiseSet,
            trailing: town == null
                ? null
                : Text(
                    town.fullName,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
          _StatCard(
            rows: [
              (
                Icons.arrow_upward,
                l10n.moonRise,
                _eventLabel(l10n, riseSet?.rise, aboveHorizon: aboveHorizon),
              ),
              (
                Icons.arrow_downward,
                l10n.moonSet,
                _eventLabel(l10n, riseSet?.set, aboveHorizon: aboveHorizon),
              ),
            ],
          ),
          SectionHeader(l10n.moonSectionUpcoming),
          _StatCard(
            rows: [
              (
                Icons.brightness_1_outlined,
                l10n.moonNextFullMoon,
                _stamp(nextFull),
              ),
              (
                Icons.brightness_3_outlined,
                l10n.moonNextNewMoon,
                _stamp(nextNew),
              ),
            ],
          ),
          SectionHeader(l10n.moonSectionCalendar),
          _Card(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.md,
            ),
            child: _calendarOf(local),
          ),
        ],
      ),
    );
  }

  /// `M/d HH:mm` in Taipei wall time — the form the rest of the page uses.
  String _stamp(DateTime utc) {
    final local = AppTime.taipei(utc);
    return '${_dayMonth.format(local)} ${_clock.format(local)}';
  }

  /// A rise or set time, or why there isn't one. A day with no moonrise is
  /// ordinary (the Moon slips ~50 minutes later daily), so it gets a real
  /// answer rather than a dash.
  String _eventLabel(
    AppLocalizations l10n,
    DateTime? event, {
    required bool aboveHorizon,
  }) {
    if (event != null) return _clock.format(AppTime.taipei(event));
    return aboveHorizon ? l10n.moonAlwaysUp : l10n.moonNoEvent;
  }
}

/// The localised name of a moon phase.
String moonPhaseName(AppLocalizations l10n, MoonPhaseName name) =>
    switch (name) {
      MoonPhaseName.newMoon => l10n.moonPhaseNew,
      MoonPhaseName.waxingCrescent => l10n.moonPhaseWaxingCrescent,
      MoonPhaseName.firstQuarter => l10n.moonPhaseFirstQuarter,
      MoonPhaseName.waxingGibbous => l10n.moonPhaseWaxingGibbous,
      MoonPhaseName.fullMoon => l10n.moonPhaseFull,
      MoonPhaseName.waningGibbous => l10n.moonPhaseWaningGibbous,
      MoonPhaseName.lastQuarter => l10n.moonPhaseLastQuarter,
      MoonPhaseName.waningCrescent => l10n.moonPhaseWaningCrescent,
    };

/// The hero: the lit globe over deep space, with the phase named beneath it.
class _MoonStage extends StatelessWidget {
  const _MoonStage({
    required this.color,
    required this.height,
    required this.shader,
    required this.error,
    required this.phase,
    required this.libration,
    required this.orientation,
    required this.title,
    required this.subtitle,
  });

  final ui.Image? color;
  final ui.Image? height;
  final ui.FragmentShader? shader;
  final Object? error;
  final MoonPhase phase;
  final Offset libration;

  /// How the globe is tilted for this observer — see `moon_orientation.dart`.
  /// Null before a place is known, in which case the canonical north-up,
  /// terminator-vertical view is drawn rather than a guessed one.
  final MoonOrientation? orientation;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Big enough to be the point of the page, capped so the readings under it
    // are still on screen on a short phone.
    final screen = MediaQuery.sizeOf(context);
    final stage = (screen.height * 0.42).clamp(300.0, 380.0);
    final disc = (stage * 0.62).clamp(180.0, 260.0);

    return SizedBox(
      height: stage,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.35),
                radius: 1.2,
                colors: [Color(0xFF16203D), Color(0xFF05070F)],
              ),
            ),
          ),
          const RepaintBoundary(
            child: CustomPaint(painter: _StarfieldPainter()),
          ),
          // A halo that grows with the lit fraction — the sky around a full
          // moon really is washed out, and a new moon really does sit in the
          // dark. It also stops the disc from looking pasted on.
          Align(
            alignment: const Alignment(0, -0.26),
            child: IgnorePointer(
              child: Container(
                width: disc * 1.9,
                height: disc * 1.9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.16 * phase.brightness),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.26),
            child: switch ((color, height, shader, error)) {
              (
                final ui.Image c,
                final ui.Image h,
                final ui.FragmentShader sh,
                _,
              ) =>
                CustomPaint(
                  size: Size.square(disc),
                  painter: _MoonPainter(
                    shader: sh,
                    color: c,
                    height: h,
                    phase: phase.angle,
                    libration: libration,
                    // Canonical view until a place is known: pole up, lit
                    // limb to the right. A guessed tilt would look confident
                    // and be wrong.
                    northBearing: orientation?.northBearing ?? 0,
                    brightLimbBearing:
                        orientation?.brightLimbBearing ?? math.pi / 2,
                  ),
                ),
              (_, _, _, final Object e) => Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  // l10n-ignore: shader failure is a developer error
                  'moon shader: $e',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
              _ => const SizedBox.square(
                dimension: 40,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: AppSpacing.xl,
            child: Column(
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white70,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A fixed field of faint stars. Deterministic — a starfield that reshuffles
/// on every scrub frame reads as noise rather than as sky.
class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter();

  /// A cheap integer hash, so the field needs no stored table and no `Random`.
  static double _unit(int seed) => ((seed * 2654435761) % 65536) / 65536;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    for (var i = 0; i < 90; i++) {
      final x = _unit(i * 3 + 1) * size.width;
      final y = _unit(i * 7 + 2) * size.height;
      final brightness = _unit(i * 11 + 3);
      canvas.drawCircle(
        Offset(x, y),
        0.4 + brightness * 0.9,
        paint..color = Colors.white.withValues(alpha: 0.15 + brightness * 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) => false;
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter({
    required this.shader,
    required this.color,
    required this.height,
    required this.phase,
    required this.libration,
    required this.northBearing,
    required this.brightLimbBearing,
  });

  final ui.FragmentShader shader;
  final ui.Image color;
  final ui.Image height;

  /// Phase angle in radians — the only thing that changes between frames.
  final double phase;

  /// The selenographic point facing Earth — the Moon's monthly rocking.
  final Offset libration;

  /// Screen bearing of the Moon's north pole, and of the middle of its lit
  /// limb — what tilts the globe the way the observer actually sees it.
  final double northBearing;
  final double brightLimbBearing;

  static final Paint _shaderPaint = Paint();

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    shader.setFloatAt(0, size.width);
    shader.setFloatAt(1, size.height);
    shader.setFloatAt(2, phase);
    shader.setFloatAt(3, libration.dx);
    shader.setFloatAt(4, libration.dy);
    shader.setFloatAt(5, northBearing);
    shader.setFloatAt(6, brightLimbBearing);
    shader.setImageSampler(0, color);
    shader.setImageSampler(1, height);
    _shaderPaint.shader = shader;
    canvas.drawRect(Offset.zero & size, _shaderPaint);
  }

  @override
  bool shouldRebuildSemantics(covariant _MoonPainter oldDelegate) => false;

  @override
  bool shouldRepaint(covariant _MoonPainter oldDelegate) =>
      phase != oldDelegate.phase ||
      libration != oldDelegate.libration ||
      northBearing != oldDelegate.northBearing ||
      brightLimbBearing != oldDelegate.brightLimbBearing ||
      color != oldDelegate.color ||
      height != oldDelegate.height ||
      !identical(shader, oldDelegate.shader);
}

/// The page's one surface: an inset, rounded container. Every group on the
/// page sits in one, so the calendar reads as a peer of the readings rather
/// than as loose widgets after them.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.medium,
      ),
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A grouped card of icon / label / value rows.
class _StatCard extends StatelessWidget {
  const _StatCard({required this.rows});

  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _Card(
      child: Column(
        children: [
          for (final (index, (icon, label, value)) in rows.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: AppSpacing.xxl + AppSpacing.md,
                color: colors.outlineVariant,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: colors.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(label, style: theme.textTheme.bodyMedium),
                  ),
                  Text(
                    value,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
