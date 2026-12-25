import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/map/map_layer.dart';
import 'package:dpip/shared/map/map_timeline.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

List<MapFrame> _frames(int n) => [
  for (var i = 0; i < n; i++)
    MapFrame(
      id: '$i',
      time: DateTime(2026, 7, 13, 7, 0).add(Duration(minutes: 10 * i)),
    ),
];

Widget _wrap({
  required List<MapFrame> frames,
  required int selectedIndex,
  required ValueChanged<int> onSelected,
  ValueChanged<bool>? onScrubbing,
  Duration? framePeriod,
  DateTime? dataTime,
  ValueListenable<String?>? readyFrameId,
}) => MaterialApp(
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 300,
        child: MapTimeline(
          frames: frames,
          selectedIndex: selectedIndex,
          onSelected: onSelected,
          onScrubbing: onScrubbing,
          framePeriod: framePeriod,
          dataTime: dataTime,
          readyFrameId: readyFrameId,
        ),
      ),
    ),
  ),
);

/// A forecast's frames straddle the present: six hours of history and sixteen
/// ahead, hourly, so index 6 is now. Anchored on the real clock because the
/// widget asks the real clock.
List<MapFrame> _forecastFrames() {
  final now = DateTime.now();
  return [
    for (var h = -6; h <= 16; h++)
      MapFrame(
        id: '$h',
        time: now.add(Duration(hours: h)),
      ),
  ];
}

void main() {
  testWidgets('backpressure warns only while output is actually suspended', (
    tester,
  ) async {
    final paused = TimelineScrubBackpressure(
      pauseThreshold: 3,
      overloadWindow: const Duration(milliseconds: 80),
      resumeDelay: const Duration(milliseconds: 100),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: MapTimelineScrubPauseNotice(paused: paused),
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('scrubbing too fast'), findsNothing);
    paused.reportDroppedFrame();
    await tester.pump();
    paused.reportDroppedFrame();
    await tester.pump();
    expect(
      find.textContaining('scrubbing too fast'),
      findsNothing,
      reason: 'isolated queue coalescing is not a user-visible pause',
    );

    paused.reportDroppedFrame();
    await tester.pump();
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.textContaining('scrubbing too fast'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 99));
    paused.reportScrubSample();
    await tester.pump(const Duration(milliseconds: 99));
    expect(paused.value, isTrue, reason: 'continued motion resets quiet');

    await tester.pump(const Duration(milliseconds: 1));
    expect(paused.value, isFalse);
    await tester.pumpAndSettle();
    expect(find.textContaining('scrubbing too fast'), findsNothing);
    expect(tester.takeException(), isNull);

    paused.reportBlockedFrame();
    await tester.pump();
    expect(
      find.textContaining('scrubbing too fast'),
      findsNothing,
      reason: 'one cold frame is an unwarmed tile band, not a fast finger',
    );

    paused.reportBlockedFrame();
    await tester.pump();
    expect(
      find.textContaining('scrubbing too fast'),
      findsOneWidget,
      reason: 'a held frame counts double, so two warn without three drops',
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(paused.value, isFalse);
    await tester.pumpAndSettle();

    paused.reportDroppedFrame();
    paused.reportDroppedFrame();
    paused.reportDroppedFrame();
    paused.resume();
    expect(paused.value, isFalse, reason: 'finger-up resumes immediately');

    await tester.pumpWidget(const SizedBox.shrink());
    paused.dispose();
  });

  testWidgets('spaced queue drops never pause timeline output', (tester) async {
    final paused = TimelineScrubBackpressure(
      pauseThreshold: 3,
      overloadWindow: const Duration(milliseconds: 50),
      resumeDelay: const Duration(milliseconds: 100),
    );

    for (var i = 0; i < 3; i++) {
      paused.reportDroppedFrame();
      await tester.pump(const Duration(milliseconds: 51));
    }

    expect(paused.value, isFalse);
    paused.dispose();
  });

  testWidgets('a held frame and a queue drop together reach the threshold', (
    tester,
  ) async {
    final paused = TimelineScrubBackpressure(
      pauseThreshold: 3,
      overloadWindow: const Duration(milliseconds: 50),
      resumeDelay: const Duration(milliseconds: 100),
    );

    paused.reportBlockedFrame();
    expect(paused.value, isFalse, reason: 'two points is not yet three');
    paused.reportDroppedFrame();
    expect(paused.value, isTrue);

    paused.resume();
    paused.dispose();
  });

  testWidgets('a forecast labels the present, not its furthest step', (
    tester,
  ) async {
    final frames = _forecastFrames();
    await tester.pumpWidget(
      _wrap(frames: frames, selectedIndex: 6, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Now'),
      findsOneWidget,
      reason: 'the frame at the present moment is the one that is now',
    );

    // And the last step — sixteen hours out — must not claim to be now, which
    // is what left the scrubber parked at the right-hand end with the whole
    // forecast behind it and nothing ahead.
    await tester.pumpWidget(
      _wrap(
        frames: frames,
        selectedIndex: frames.length - 1,
        onSelected: (_) {},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Now'), findsNothing);
  });

  testWidgets('history and future frames carry their own era labels', (
    tester,
  ) async {
    final frames = _forecastFrames(); // 6 hours back, 16 ahead; index 6 is now
    await tester.pumpWidget(
      _wrap(frames: frames, selectedIndex: 2, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Past'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(frames: frames, selectedIndex: 12, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Future'), findsOneWidget);
    expect(find.text('Past'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading frame mutes era and time until tiles are ready', (
    tester,
  ) async {
    final frames = _frames(10);
    final readyFrameId = ValueNotifier<String?>(frames.last.id);
    await tester.pumpWidget(
      _wrap(
        frames: frames,
        selectedIndex: 9,
        onSelected: (_) {},
        readyFrameId: readyFrameId,
      ),
    );
    await tester.pumpAndSettle();

    final readyEraColor = tester.widget<Text>(find.text('Now')).style?.color;
    final readyTimeColor = tester.widget<Text>(find.text('08:30')).style?.color;
    final spinner = find.byKey(const ValueKey('timeline-frame-loading'));
    expect(tester.widget<AnimatedOpacity>(spinner).opacity, 0);

    readyFrameId.value = frames[8].id;
    // An indeterminate progress indicator deliberately schedules frames for as
    // long as loading lasts, so pump once rather than waiting for quiescence.
    await tester.pump();

    final context = tester.element(find.byType(MapTimeline));
    final loadingColor = Theme.of(context).colorScheme.onSurfaceVariant;
    expect(tester.widget<Text>(find.text('Now')).style?.color, loadingColor);
    expect(tester.widget<Text>(find.text('08:30')).style?.color, loadingColor);
    expect(tester.widget<AnimatedOpacity>(spinner).opacity, 1);

    readyFrameId.value = frames.last.id;
    await tester.pump(const Duration(milliseconds: 20));
    readyFrameId.value = frames[8].id;
    await tester.pump(const Duration(milliseconds: 20));
    readyFrameId.value = frames.last.id;
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text('Now')).style?.color, readyEraColor);
    expect(
      tester.widget<Text>(find.text('08:30')).style?.color,
      readyTimeColor,
    );
    expect(tester.widget<AnimatedOpacity>(spinner).opacity, 0);
    expect(
      tester.takeException(),
      isNull,
      reason: 'rapid ready/loading transitions keep one spinner element',
    );
  });

  testWidgets(
    'labels the newest selected frame as "now" without layout error',
    (tester) async {
      final frames = _frames(10);
      await tester.pumpWidget(
        _wrap(frames: frames, selectedIndex: 9, onSelected: (_) {}),
      );
      await tester.pumpAndSettle();

      expect(find.text('Now'), findsOneWidget); // newest under the scrubber
      expect(find.text('Observed'), findsOneWidget); // the date's label
      expect(find.text('2026/07/13'), findsOneWidget); // date of the selection
      expect(
        find.text('08:30'),
        findsWidgets,
      ); // 07:00 + 9*10min, big label + tick
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('scrubbing to an older frame reports a smaller index', (
    tester,
  ) async {
    final frames = _frames(10);
    var selected = 9;
    await tester.pumpWidget(
      _wrap(frames: frames, selectedIndex: 9, onSelected: (i) => selected = i),
    );
    await tester.pumpAndSettle();

    // Drag the ruler right → older frames move under the centre scrubber.
    await tester.drag(find.byType(ListView), const Offset(3 * 14.0, 0));
    await tester.pumpAndSettle();

    expect(selected, lessThan(9));
    expect(selected, greaterThanOrEqualTo(0));
    expect(find.text('Now'), findsNothing); // no longer the newest
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'scrubbing away and back to newest still reports the newest index',
    (tester) async {
      // Parent keeps selectedIndex stale during scrub (no setState) — returning
      // to "now" must still fire onSelected, or the map stays on now−1.
      final frames = _frames(10);
      final reported = <int>[];
      await tester.pumpWidget(
        _wrap(frames: frames, selectedIndex: 9, onSelected: reported.add),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(3 * 14.0, 0));
      await tester.pumpAndSettle();
      expect(reported, isNotEmpty);
      expect(reported.last, lessThan(9));

      await tester.drag(find.byType(ListView), const Offset(-3 * 14.0, 0));
      await tester.pumpAndSettle();

      expect(reported.last, 9);
      expect(find.text('Now'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('crossing a frame rebuilds only the two ticks it moves between', (
    tester,
  ) async {
    final reported = <int>[];
    await tester.pumpWidget(
      _wrap(
        frames: _frames(60),
        selectedIndex: 30,
        onSelected: reported.add,
        onScrubbing: (_) {},
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    // Past the touch slop, so every later move is pure scrolling.
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    reported.clear();

    // Only ticks already on the ruler count: scrolling also mounts new ones.
    final mounted = find
        .byWidgetPredicate((widget) => '${widget.runtimeType}' == '_Tick')
        .evaluate()
        .toSet();
    var rebuiltTicks = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (mounted.contains(element)) rebuiltTicks++;
    };
    try {
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(2, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
    } finally {
      debugOnRebuildDirtyWidget = null;
    }

    expect(mounted.length, greaterThan(10));
    expect(reported, isNotEmpty);
    expect(rebuiltTicks, reported.length * 2);
    await gesture.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
  });

  testWidgets('a release waits for an input-quiet window before settling', (
    tester,
  ) async {
    final states = <bool>[];
    await tester.pumpWidget(
      _wrap(
        frames: _frames(40),
        selectedIndex: 20,
        onSelected: (_) {},
        onScrubbing: states.add,
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(const Offset(41, 0));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 119));

    expect(states, [
      true,
    ], reason: 'finger-up and the alignment snap are not a cold-load boundary');

    await tester.pump(const Duration(milliseconds: 1));
    expect(states, [true, false]);
  });

  testWidgets('rapid consecutive drags report only the final settle', (
    tester,
  ) async {
    final states = <bool>[];
    await tester.pumpWidget(
      _wrap(
        frames: _frames(80),
        selectedIndex: 40,
        onSelected: (_) {},
        onScrubbing: states.add,
      ),
    );
    await tester.pumpAndSettle();

    final centre = tester.getCenter(find.byType(ListView));
    for (var i = 0; i < 20; i++) {
      final gesture = await tester.startGesture(centre);
      await gesture.moveBy(Offset(i.isEven ? 84 : -84, 0));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(
      states.where((state) => !state),
      isEmpty,
      reason: 'each new touch must cancel the preceding settle timer',
    );

    await tester.pumpAndSettle();
    expect(states, [true, false]);
  });

  testWidgets(
    'a frame period renders the big label as a range, ticks stay start times',
    (tester) async {
      final frames = _frames(10); // 07:00 + 9×10 min → newest 08:30
      await tester.pumpWidget(
        _wrap(
          frames: frames,
          selectedIndex: 9,
          onSelected: (_) {},
          framePeriod: const Duration(hours: 1),
        ),
      );
      await tester.pumpAndSettle();

      // The selected frame starts at 08:30 and covers the following hour.
      expect(find.text('08:30 – 09:30'), findsOneWidget);
      // Ticks keep their bare start times (every fourth slot is labelled).
      expect(find.text('08:20'), findsOneWidget);
      expect(find.text('08:30'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a data time renders as a line under the caption', (
    tester,
  ) async {
    final frames = _frames(10);
    await tester.pumpWidget(
      _wrap(
        frames: frames,
        selectedIndex: 9,
        onSelected: (_) {},
        dataTime: DateTime(2026, 7, 13, 6, 0),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data 7/13 06:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a UTC-flagged frame renders in local time, not verbatim UTC', (
    tester,
  ) async {
    // The lightning bug: DateFormat prints a `isUtc: true` DateTime as
    // UTC (+00:00), so a strike at 22:34 Taipei read as 22:34 only because
    // devices here share the zone — anywhere else it read an hour/… off.
    // Same for any layer minting UTC frames (moon page). The ruler must
    // show the frame in the device's local time.
    final utc = DateTime.utc(2026, 7, 13, 14, 30); // 22:30 in UTC+8
    final frames = [MapFrame(id: '0', time: utc)];
    await tester.pumpWidget(
      _wrap(frames: frames, selectedIndex: 0, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();

    final localHours = utc.toLocal();
    final expected =
        '${localHours.hour.toString().padLeft(2, '0')}:'
        '${localHours.minute.toString().padLeft(2, '0')}';
    // The big label uses HH:mm; ticks format the same instant.
    expect(find.text(expected), findsWidgets);
    // And the date line (yyyy/MM/dd) must reflect the local day too — a UTC
    // frame across midnight would otherwise print the UTC date.
    final localDate =
        '${localHours.year}/${localHours.month.toString().padLeft(2, '0')}/'
        '${localHours.day.toString().padLeft(2, '0')}';
    expect(find.text(localDate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'switching to another layer\u0027s frames re-centres on its newest frame',
    (tester) async {
      final first = _frames(10);
      await tester.pumpWidget(
        _wrap(frames: first, selectedIndex: 9, onSelected: (_) {}),
      );
      await tester.pumpAndSettle();
      expect(find.text('08:30'), findsWidgets); // newest of the first set

      // The scaffold hands a brand-new list instance (the newly selected
      // layer's frames) plus that layer's newest index.
      final second = _frames(6);
      await tester.pumpWidget(
        _wrap(frames: second, selectedIndex: 5, onSelected: (_) {}),
      );
      await tester.pumpAndSettle();

      // The ruler re-labelled and re-centred — the old set is gone and the
      // new newest frame sits under the scrubber as "now".
      expect(find.text('Now'), findsOneWidget);
      expect(find.text('07:50'), findsWidgets); // 07:00 + 5×10 min
      expect(find.text('08:30'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the ruler is one adjustable slider for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final frames = _frames(10);
    final reported = <int>[];
    final scrubbing = <bool>[];
    await tester.pumpWidget(
      _wrap(
        frames: frames,
        selectedIndex: 5,
        onSelected: reported.add,
        onScrubbing: scrubbing.add,
      ),
    );
    await tester.pumpAndSettle();

    final slider = find.semantics.byLabel('Timeline');
    expect(slider, findsOne);
    // 07:00 + 5 × 10 min. Frame 9 is "now", so frame 5 is history.
    expect(
      tester.getSemantics(find.byType(ListView)),
      isNot(matchesSemantics(label: 'Timeline')),
      reason: 'the tick labels are excluded, not a second focus target',
    );
    final node = slider.evaluate().single;
    expect(node.getSemanticsData().flagsCollection.isSlider, isTrue);
    expect(node.value, 'Past 07:50, 2026/07/13');
    expect(node.increasedValue, 'Past 08:00, 2026/07/13');
    expect(node.decreasedValue, 'Past 07:40, 2026/07/13');

    tester.semantics.increase(slider);
    await tester.pumpAndSettle();
    // Past the scrub's input-quiet window, so it settles.
    await tester.pump(const Duration(milliseconds: 200));
    expect(reported.last, 6);
    expect(slider.evaluate().single.value, 'Past 08:00, 2026/07/13');
    expect(scrubbing, [
      true,
      false,
    ], reason: 'a step settles like a short fling, so a raster layer loads it');

    tester.semantics.decrease(slider);
    tester.semantics.decrease(slider);
    await tester.pumpAndSettle();
    expect(reported.last, 4);
    expect(find.text('07:40'), findsWidgets);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the slider stops at both ends of the frames', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(frames: _frames(3), selectedIndex: 2, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();

    final node = find.semantics.byLabel('Timeline').evaluate().single;
    final data = node.getSemanticsData();
    expect(node.value, 'Now 07:20, 2026/07/13');
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.hasAction(SemanticsAction.decrease), isTrue);
    expect(node.increasedValue, isEmpty);
    semantics.dispose();
  });
}
