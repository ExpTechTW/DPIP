/// The traced path over the map: the marching-ants line, its painter, and the
/// edges the painter walks.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The traced path as an animated dashed line — marching ants.
///
/// Painted in the Flutter overlay rather than as a MapLibre line layer
/// because the animation would otherwise have to rewrite `line-dasharray`
/// through the platform channel every frame. Here one `CustomPaint` repaints
/// per frame, and the platform channel is hit once per camera settle (the
/// projection).
///
/// [segments] are already in the overlay's coordinate space; the painter
/// never needs the map.
class MeshRouteOverlay extends StatefulWidget {
  const MeshRouteOverlay({
    super.key,
    required this.segments,
    required this.color,
  });

  final List<List<Offset>> segments;
  final Color color;

  @override
  State<MeshRouteOverlay> createState() => _MeshRouteOverlayState();
}

class _MeshRouteOverlayState extends State<MeshRouteOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Precomputed polyline edges built once per projection.
  ///
  /// Only [_phase] changes between frames — walking straight edges directly
  /// into a single [Path] avoids both widget rebuilds (passing [_phase] as
  /// `CustomPainter.repaint`) and per-dash `PathMetric.extractPath` native
  /// `Path` allocations at 60 Hz.
  late List<_PolylineEdges> _polylines = _buildPolylines(widget.segments);

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  void _syncAnimation() {
    if (_polylines.isNotEmpty) {
      if (!_phase.isAnimating) _phase.repeat();
    } else if (_phase.isAnimating) {
      _phase.stop();
    }
  }

  static List<_PolylineEdges> _buildPolylines(List<List<Offset>> segments) {
    final result = <_PolylineEdges>[];
    for (final segment in segments) {
      if (segment.length < 2) continue;
      final edges = <_RouteEdge>[];
      var total = 0.0;
      for (var i = 0; i + 1 < segment.length; i++) {
        final a = segment[i];
        final b = segment[i + 1];
        final dx = b.dx - a.dx;
        final dy = b.dy - a.dy;
        final len = math.sqrt(dx * dx + dy * dy);
        if (len <= 0) continue;
        final invLen = 1.0 / len;
        edges.add((
          ax: a.dx,
          ay: a.dy,
          bx: b.dx,
          by: b.dy,
          ux: dx * invLen,
          uy: dy * invLen,
          start: total,
          end: total + len,
        ));
        total += len;
      }
      if (edges.isNotEmpty) {
        result.add((edges: edges, totalLength: total));
      }
    }
    return result;
  }

  @override
  void didUpdateWidget(MeshRouteOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.segments, widget.segments)) {
      _polylines = _buildPolylines(widget.segments);
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RoutePainter(
            segments: widget.segments,
            polylines: _polylines,
            color: widget.color,
            phase: _phase,
          ),
        ),
      ),
    );
  }
}

typedef _RouteEdge = ({
  double ax,
  double ay,
  double bx,
  double by,
  double ux,
  double uy,
  double start,
  double end,
});

typedef _PolylineEdges = ({List<_RouteEdge> edges, double totalLength});

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.segments,
    required this.polylines,
    required this.color,
    required this.phase,
  }) : super(repaint: phase);

  final List<List<Offset>> segments;
  final List<_PolylineEdges> polylines;
  final Color color;

  /// 0..1 — where the dash pattern sits along the path; drives repaint directly
  /// without rebuilding the widget tree.
  final Animation<double> phase;

  static const double _dash = 10;
  static const double _gap = 8;

  static final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static final Paint _dotPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (polylines.isEmpty) return;
    _strokePaint.color = color;
    const cycle = _dash + _gap;
    final offset = phase.value * cycle;
    final dashPath = Path();

    for (final poly in polylines) {
      final edges = poly.edges;
      final total = poly.totalLength;
      var edgeIdx = 0;
      var distance = offset;
      while (distance < total) {
        final end = math.min(distance + _dash, total);
        while (edgeIdx < edges.length && edges[edgeIdx].end <= distance) {
          edgeIdx++;
        }
        if (edgeIdx >= edges.length) break;
        var e = edges[edgeIdx];
        final t0 = distance - e.start;
        dashPath.moveTo(e.ax + e.ux * t0, e.ay + e.uy * t0);
        while (e.end < end && edgeIdx + 1 < edges.length) {
          dashPath.lineTo(e.bx, e.by);
          edgeIdx++;
          e = edges[edgeIdx];
        }
        final t1 = end - e.start;
        dashPath.lineTo(e.ax + e.ux * t1, e.ay + e.uy * t1);
        distance += cycle;
      }
    }
    canvas.drawPath(dashPath, _strokePaint);

    // Endpoints as dots, so the path says where it starts and where it ends
    // even when the dashed line between them is broken by a hop without a
    // position.
    _dotPaint.color = color;
    for (final segment in segments) {
      canvas.drawCircle(segment.first, 4.5, _dotPaint);
      canvas.drawCircle(segment.last, 4.5, _dotPaint);
    }
  }

  @override
  bool shouldRebuildSemantics(_RoutePainter oldDelegate) => false;

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      !identical(oldDelegate.polylines, polylines) ||
      oldDelegate.color != color ||
      !identical(oldDelegate.phase, phase);
}
