/// Screen-space Flutter callouts for typhoon forecast points.
///
/// Full CWA-style forecast cards projected via `toScreenLocation`. Layout is
/// vertical only (above / below); leaders attach to the chip edge facing the
/// point. Hidden while the map gesture is active; restored on release / idle.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:dpip/features/map/presentation/typhoon/callouts/forecast_callout_card.dart';
import 'package:dpip/features/map/presentation/typhoon/callouts/forecast_callout_leaders.dart';
import 'package:dpip/features/map/presentation/typhoon/callouts/forecast_callout_placement.dart';
import 'package:dpip/features/map/presentation/typhoon/typhoon_layer.dart';
import 'package:dpip/features/typhoon/domain/typhoon_track.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

/// Min zoom before forecast Flutter tips appear.
const double kTyphoonCalloutMinZoom = 4.0;

/// Flutter overlay: full forecast cards + leader lines over the map.
class TyphoonForecastCalloutOverlay extends StatefulWidget {
  const TyphoonForecastCalloutOverlay({super.key, required this.layer});

  final TyphoonMapLayer layer;

  @override
  State<TyphoonForecastCalloutOverlay> createState() =>
      _TyphoonForecastCalloutOverlayState();
}

class _TyphoonForecastCalloutOverlayState
    extends State<TyphoonForecastCalloutOverlay> {
  List<PlacedForecastCallout> _placed = const [];
  int _gen = 0;
  MapLibreMapController? _boundController;

  @override
  void initState() {
    super.initState();
    widget.layer.track.addListener(_schedule);
    widget.layer.selectedCycloneKey.addListener(_schedule);
    widget.layer.tapped.addListener(_schedule);
    widget.layer.suppressCallouts.addListener(_onSuppress);
    widget.layer.showForecastCallouts.addListener(_onToggleCallouts);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bindController();
      _schedule();
    });
  }

  @override
  void didUpdateWidget(covariant TyphoonForecastCalloutOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bindController();
      _schedule();
    });
  }

  @override
  void dispose() {
    _boundController?.removeListener(_onController);
    widget.layer.track.removeListener(_schedule);
    widget.layer.selectedCycloneKey.removeListener(_schedule);
    widget.layer.tapped.removeListener(_schedule);
    widget.layer.suppressCallouts.removeListener(_onSuppress);
    widget.layer.showForecastCallouts.removeListener(_onToggleCallouts);
    super.dispose();
  }

  void _bindController() {
    final c = widget.layer.mapController;
    if (identical(c, _boundController)) return;
    _boundController?.removeListener(_onController);
    _boundController = c;
    _boundController?.addListener(_onController);
  }

  void _onToggleCallouts() {
    if (!widget.layer.showForecastCallouts.value) {
      _invalidateAndHide();
      return;
    }
    _schedule();
  }

  /// MapLibre notifies on camera-move start/idle — hide immediately on move
  /// so a late `toScreenLocationBatch` can't paint tips mid-pan.
  void _onController() {
    final c = _boundController;
    if (c == null || !mounted) return;
    if (c.isCameraMoving) {
      _invalidateAndHide();
    }
  }

  void _onSuppress() {
    // Some MapLibre gesture paths can miss the "end" edge and leave
    // suppressCallouts stuck true; always reschedule so callouts recover.
    _schedule();
  }

  void _invalidateAndHide() {
    _gen++; // drop any in-flight reproject
    if (_placed.isNotEmpty) setState(() => _placed = const []);
  }

  bool get _blocked {
    return !widget.layer.showForecastCallouts.value;
  }

  void _schedule() {
    _bindController();
    if (_blocked) {
      _invalidateAndHide();
      return;
    }
    final gen = ++_gen;
    unawaited(_reproject(gen));
  }

  void _clearIfPlaced() {
    if (mounted && _placed.isNotEmpty) setState(() => _placed = const []);
  }

  Future<void> _reproject(int gen) async {
    final controller = widget.layer.mapController;
    if (controller == null || !mounted) {
      _clearIfPlaced();
      return;
    }
    if (_blocked || gen != _gen) {
      if (gen == _gen) _clearIfPlaced();
      return;
    }
    final zoom = controller.cameraPosition?.zoom ?? 0;
    if (zoom < kTyphoonCalloutMinZoom) {
      if (gen == _gen) _clearIfPlaced();
      return;
    }
    // Every active cyclone's forecast — not just the focused one — each
    // sorted by lead time on its own track so the thinning/placement walk
    // below stays a sensible pass along that one storm's points.
    final tracks = <List<TrackForecast>>[
      for (final t
          in widget.layer.track.value?.cyclones ?? const <TyphoonTrack>[])
        if (t.forecast.isNotEmpty)
          ([...t.forecast]..sort((a, b) => a.tau.compareTo(b.tau))),
    ];
    if (tracks.isEmpty) {
      if (gen == _gen) _clearIfPlaced();
      return;
    }
    final stride = forecastCalloutStride(zoom);

    late final List<math.Point<num>> screens;
    try {
      screens = await controller.toScreenLocationBatch([
        for (final ordered in tracks)
          for (final f in ordered) LatLng(f.latitude, f.longitude),
      ]);
    } catch (_) {
      if (gen == _gen) _clearIfPlaced();
      return;
    }
    // Re-check after the await — a pan may have started while we projected.
    if (!mounted || gen != _gen || _blocked) {
      if (gen == _gen) _clearIfPlaced();
      return;
    }

    final size = MediaQuery.sizeOf(context);
    // Matched by value, not `tau` — two storms can share a lead time, and
    // `TrackForecast` is a plain value type so this still lands on the exact
    // tapped point regardless of which storm it belongs to.
    final tappedForecast = widget.layer.forecastForLabel(
      widget.layer.tapped.value,
    );

    final placed = placeForecastCallouts(
      tracks: tracks,
      screens: screens,
      stride: stride,
      viewport: size,
      tapped: tappedForecast,
    );
    if (!mounted || gen != _gen || _blocked) return;
    setState(() => _placed = placed);
  }

  @override
  Widget build(BuildContext context) {
    if (_placed.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        CustomPaint(
          painter: ForecastLeaderPainter(
            callouts: _placed,
            color: colors.tertiary.withValues(alpha: 0.9),
          ),
          size: Size.infinite,
        ),
        for (final c in _placed)
          Positioned(
            left: c.tip.dx,
            top: c.tip.dy,
            width: c.width,
            child: ForecastCalloutCard(data: c.data, selected: c.selected),
          ),
      ],
    );
  }
}
