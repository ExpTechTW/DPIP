import 'dart:math' as math;
import 'dart:ui' as ui;

/// A shooting star's state for one frame.
///
/// Like lightning, a meteor is not simulated: it is a pure function of the
/// animation time, so a frame that is skipped or painted twice costs nothing
/// and a stopped sky resumes mid-streak instead of restarting it.
class MeteorFrame {
  /// 0 as the streak appears, 1 as it burns out.
  final double progress;

  /// Which meteor this is. Fixes its path, so every frame of one streak
  /// draws the same line.
  final int id;

  const MeteorFrame({required this.progress, required this.id});

  static const MeteorFrame none = MeteorFrame(progress: 0, id: 0);

  bool get isActive => progress > 0 && progress < 1;

  @override
  bool operator ==(Object other) =>
      other is MeteorFrame && other.progress == progress && other.id == id;

  @override
  int get hashCode => Object.hash(progress, id);
}

/// The night is cut into windows this long, in seconds, and each holds at
/// most one meteor.
const double kSkyMeteorWindow = 11.0;

/// The share of windows that hold one. With [kSkyMeteorWindow] that is a
/// streak every twenty seconds or so: often enough to be seen in a glance at
/// the home page, rare enough to still be a surprise.
const double kSkyMeteorChance = 0.55;

/// A value in `[0, 1)` fixed by [n] and [salt].
double _unit(int n, int salt) {
  var x = (n * 0x9E3779B1 + salt * 0x85EBCA6B) & 0xFFFFFFFF;
  x ^= x >> 15;
  x = (x * 0x2C1B3C6D) & 0xFFFFFFFF;
  x ^= x >> 12;
  x = (x * 0x297A2D39) & 0xFFFFFFFF;
  x ^= x >> 15;
  return x / 4294967296.0;
}

/// The meteor crossing the sky at animation [time], if there is one.
MeteorFrame skyMeteorAt(double time) {
  if (time < 0) return MeteorFrame.none;
  final window = (time / kSkyMeteorWindow).floor();
  if (_unit(window, 1) >= kSkyMeteorChance) return MeteorFrame.none;
  final duration = 0.65 + 0.45 * _unit(window, 2);
  // Anywhere in the window that leaves it room to finish, so two meteors
  // never overlap and the gap between them is never the same twice.
  final start =
      window * kSkyMeteorWindow +
      _unit(window, 3) * (kSkyMeteorWindow - duration);
  final progress = (time - start) / duration;
  if (progress <= 0 || progress >= 1) return MeteorFrame.none;
  // Window 0 would be id 0, which is [MeteorFrame.none]'s.
  return MeteorFrame(progress: progress, id: window + 1);
}

/// Where [meteor] is on a canvas of [size]: the bright head and the end of
/// the trail behind it.
({ui.Offset head, ui.Offset tail}) skyMeteorPath(
  MeteorFrame meteor,
  ui.Size size,
) {
  final id = meteor.id;
  final w = size.width;
  final h = size.height;
  final rightward = _unit(id, 5) < 0.5;
  // Starts high, and on the side it will travel away from, so the whole
  // streak stays on screen.
  final x0 =
      (rightward ? 0.08 + 0.42 * _unit(id, 6) : 0.50 + 0.42 * _unit(id, 6)) * w;
  final y0 = (0.04 + 0.20 * _unit(id, 7)) * h;
  final angle = (16.0 + 26.0 * _unit(id, 8)) * math.pi / 180.0;
  final dx = math.cos(angle) * (rightward ? 1.0 : -1.0);
  final dy = math.sin(angle);
  final travel = (0.34 + 0.20 * _unit(id, 9)) * w;
  final trail = (0.16 + 0.12 * _unit(id, 10)) * w;

  final p = meteor.progress;
  final head = ui.Offset(x0 + dx * travel * p, y0 + dy * travel * p);
  // The trail pays out behind the head over the first quarter of the path.
  final length = trail * math.min(1.0, p * 4.0);
  return (head: head, tail: head - ui.Offset(dx * length, dy * length));
}

/// How bright [meteor] is at this point of its path, 0 … 1: up fast, then a
/// long fade as it burns out.
double skyMeteorGlow(MeteorFrame meteor) {
  final p = meteor.progress;
  if (p <= 0 || p >= 1) return 0.0;
  final rise = math.min(1.0, p / 0.12);
  final fall = 1.0 - p;
  return rise * math.sqrt(fall);
}

/// Draws [meteor] at [opacity]. [paint] is the caller's scratch paint.
///
/// Two primitives and no shader of its own: a stroke whose gradient runs
/// from nothing at the tail to white at the head, and a dot on the head.
void paintMeteor(
  ui.Canvas canvas,
  ui.Size size,
  MeteorFrame meteor,
  ui.Paint paint, {
  required double opacity,
}) {
  final glow = skyMeteorGlow(meteor) * opacity.clamp(0.0, 1.0);
  if (glow < 0.01) return;
  final path = skyMeteorPath(meteor, size);
  final alpha = (glow * 255).round();
  final white = ui.Color.fromARGB(alpha, 255, 255, 255);
  final width = math.max(1.2, size.width * 0.0045);

  paint
    ..blendMode = ui.BlendMode.plus
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..strokeWidth = width
    ..shader = ui.Gradient.linear(path.tail, path.head, [
      const ui.Color(0x00FFFFFF),
      ui.Color.fromARGB(alpha, 214, 228, 255),
    ]);
  canvas.drawLine(path.tail, path.head, paint);

  paint
    ..shader = null
    ..style = ui.PaintingStyle.fill
    ..color = white;
  canvas.drawCircle(path.head, width * 0.85, paint);
}
