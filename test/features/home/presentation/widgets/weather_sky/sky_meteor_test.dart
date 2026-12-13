/// A meteor is a function of the animation time and nothing else. That is
/// what lets the sky skip frames, stop and resume without a streak ever
/// jumping or starting over — and it is only true while the function is
/// deterministic, one-at-a-time and on screen.
library;

import 'dart:ui' show Size;

import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_frame_pace.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/sky_meteor.dart';
import 'package:dpip/features/home/presentation/widgets/weather_sky/weather_sky_painter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Every meteor in the first [seconds], as (id, first time, last time).
  List<({int id, double from, double to})> streaks(double seconds) {
    final found = <({int id, double from, double to})>[];
    int? id;
    var from = 0.0;
    var last = 0.0;
    for (var t = 0.0; t < seconds; t += 0.01) {
      final m = skyMeteorAt(t);
      if (m.isActive && m.id != id) {
        if (id != null) found.add((id: id, from: from, to: last));
        id = m.id;
        from = t;
      }
      if (!m.isActive && id != null) {
        found.add((id: id, from: from, to: last));
        id = null;
      }
      last = t;
    }
    return found;
  }

  test('the same time is the same meteor', () {
    for (final t in [3.0, 47.25, 512.5, 9000.125]) {
      expect(skyMeteorAt(t), skyMeteorAt(t));
    }
    expect(skyMeteorAt(-5), MeteorFrame.none);
    expect(MeteorFrame.none.isActive, isFalse);
  });

  test('meteors come one at a time, each inside its own window', () {
    final all = streaks(3600);
    // An hour of night: about one window in two, of some 327.
    expect(all.length, inInclusiveRange(120, 240));
    expect({for (final s in all) s.id}.length, all.length);

    for (var i = 0; i < all.length; i++) {
      final s = all[i];
      final length = s.to - s.from;
      expect(length, inInclusiveRange(0.6, 1.15), reason: 'streak ${s.id}');
      // A streak never straddles a window, so two can never be up at once.
      expect(
        (s.from / kSkyMeteorWindow).floor(),
        (s.to / kSkyMeteorWindow).floor(),
      );
      if (i > 0) expect(s.from, greaterThan(all[i - 1].to));
    }
  });

  test('progress runs forward through a streak', () {
    final first = streaks(600).first;
    var previous = 0.0;
    for (var t = first.from; t <= first.to; t += 0.01) {
      final m = skyMeteorAt(t);
      expect(m.id, first.id);
      expect(m.progress, greaterThan(previous));
      previous = m.progress;
    }
    expect(previous, greaterThan(0.95));
  });

  test('every streak stays on screen and falls', () {
    const size = Size(360, 620);
    for (final s in streaks(1800)) {
      final start = skyMeteorPath(MeteorFrame(progress: 0.001, id: s.id), size);
      final end = skyMeteorPath(MeteorFrame(progress: 0.999, id: s.id), size);
      for (final point in [start.head, end.head, end.tail]) {
        expect(point.dx, inInclusiveRange(0, size.width), reason: '${s.id}');
        expect(point.dy, inInclusiveRange(0, size.height * 0.6));
      }
      expect(end.head.dy, greaterThan(start.head.dy));
      // The trail has not paid out at the start, and lies behind the head.
      expect((start.head - start.tail).distance, lessThan(1));
      expect((end.head - end.tail).distance, greaterThan(size.width * 0.15));
      expect(end.tail.dy, lessThan(end.head.dy));
    }
  });

  test('a streak flares up fast and burns out slowly', () {
    double glow(double p) => skyMeteorGlow(MeteorFrame(progress: p, id: 4));
    expect(glow(0), 0);
    expect(glow(1), 0);
    expect(glow(0.12), greaterThan(0.9));
    expect(glow(0.06), lessThan(glow(0.12)));
    expect(glow(0.5), lessThan(glow(0.12)));
    expect(glow(0.9), lessThan(glow(0.5)));
    expect(glow(0.9), greaterThan(0));
  });

  test('a meteor borrows the fast frame budget while it lasts', () {
    Duration pace({required bool meteor}) => skyFrameInterval(
      rain: 0,
      snow: 0,
      lightning: LightningFrame.none,
      meteor: meteor,
    );
    expect(pace(meteor: true), kSkyRainInterval);
    expect(pace(meteor: false), greaterThan(kSkyRainInterval));
  });
}
