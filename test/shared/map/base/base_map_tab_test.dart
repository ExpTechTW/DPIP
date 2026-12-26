import 'dart:async';

import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/network/region/region_selection.dart';
import 'package:dpip/core/settings/settings_store.dart';
import 'package:dpip/shared/map/base/base_map.dart';
import 'package:dpip/shared/navigation/refresh_on_appear.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// A fake platform that completes the map lifecycle (`buildView` →
/// `onPlatformViewCreated` → controller) and records every
/// [MapLibrePlatform.setRenderPaused] call. Everything else a real controller
/// might touch is absorbed by `noSuchMethod` — these tests only exercise the
/// visibility↔render state machine.
class _FakePlatform extends MapLibrePlatform {
  final paused = <bool>[];
  int buildCount = 0;

  /// One native view however often the widget rebuilds, as on a device — for
  /// tests that change a `BaseMap` parameter and so rebuild the map widget in
  /// place. Off by default: the recreate tests rely on a second `buildView`
  /// being a second view.
  bool oneView = false;

  /// Thrown by the next resume, standing in for whatever the native side
  /// reports back through the method channel.
  Object? resumeError;

  /// Holds a resume open until completed — the native side takes its time to
  /// confirm a frame, and the map's situation can change while it does.
  Completer<void>? resumeGate;

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    if (!oneView || buildCount == 0) onPlatformViewCreated(buildCount++);
    return const SizedBox.shrink();
  }

  @override
  Future<void> setRenderPaused(bool paused) async {
    this.paused.add(paused);
    final error = resumeError;
    if (paused) return;
    await resumeGate?.future;
    if (error != null) throw error;
  }

  @override
  void noSuchMethod(Invocation invocation) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePlatform platform;

  setUp(() {
    platform = _FakePlatform();
    final previous = MapLibrePlatform.createInstance;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    MapLibrePlatform.createInstance = () => platform;
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            Provider<TownDirectory>.value(
              // The style string needs a (empty) directory for its town labels —
              // a real one is the app bootstrap's job.
              value: TownDirectory.fromJson(const {}),
            ),
            // The basemap host is pinned to the selected LB region (see
            // [staticLbOrigin]), so the map needs a selection to read.
            ChangeNotifierProvider<RegionSelection>.value(
              value: RegionSelection(SettingsStore.inMemory(const {})),
            ),
          ],
          child: child,
        ),
      ),
    );
    // Let the platform view callback run and the controller report in.
    await tester.pump();
  }

  testWidgets('a map owned by another tab pauses once the controller is up', (
    tester,
  ) async {
    final visibleTab = VisibleTab(0);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    expect(platform.paused, [
      true,
    ], reason: 'hidden at birth → paused on ready');
  });

  testWidgets('returning to the owning tab resumes rendering', (tester) async {
    final visibleTab = VisibleTab(0);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    visibleTab.value = 2;
    await tester.pump();
    expect(platform.paused, [true, false]);
  });

  testWidgets('iOS pauses and resumes the retained native view in place', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final visibleTab = VisibleTab(2);
      await pump(
        tester,
        VisibleTabScope(
          visibleTab: visibleTab,
          child: const BaseMap(tabIndex: 2),
        ),
      );

      visibleTab.value = 0;
      await tester.pump();
      visibleTab.value = 2;
      await tester.pump();

      expect(platform.paused, [true, false]);
      expect(platform.buildCount, 1);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('iOS recreates only after verified native resume failure', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final visibleTab = VisibleTab(2);
      final created = <MapLibreMapController>[];
      final invalidated = <MapLibreMapController>[];
      platform.resumeError = StateError('native renderer did not resume');
      await pump(
        tester,
        VisibleTabScope(
          visibleTab: visibleTab,
          child: BaseMap(
            tabIndex: 2,
            recreateOnReturn: true,
            onMapCreated: created.add,
            onMapInvalidated: invalidated.add,
          ),
        ),
      );

      visibleTab.value = 0;
      await tester.pump();
      expect(platform.buildCount, 1, reason: 'hiding retains the current view');

      visibleTab.value = 2;
      await tester.pump();
      await tester.pump();

      expect(platform.paused, [true, false]);
      expect(platform.buildCount, 2);
      expect(created, hasLength(2));
      expect(invalidated, [created.first]);
      expect(created.last, isNot(same(created.first)));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a surface with no window is left alone, not rebuilt', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final visibleTab = VisibleTab(2);
      final created = <MapLibreMapController>[];
      final invalidated = <MapLibreMapController>[];
      // What the fork reports for a view that is not in the hierarchy: it
      // cannot render, so the watchdog times out waiting for a frame. A route
      // whose exit transition go_router froze is in exactly this state when its
      // branch is selected again.
      platform.resumeError = PlatformException(
        code: 'map_resume_timeout',
        message: 'MapLibre did not render a frame after resume.',
        details: const {
          'window': false,
          'hidden': false,
          'frame': '{{0, 0}, {402, 874}}',
        },
      );
      await pump(
        tester,
        VisibleTabScope(
          visibleTab: visibleTab,
          child: BaseMap(
            tabIndex: 2,
            recreateOnReturn: true,
            onMapCreated: created.add,
            onMapInvalidated: invalidated.add,
          ),
        ),
      );

      visibleTab.value = 0;
      await tester.pump();
      visibleTab.value = 2;
      await tester.pump();
      await tester.pump();

      expect(platform.paused, [true, false], reason: 'the resume still ran');
      // Rebuilding costs a style reload and every layer remount, on a map that
      // is off screen precisely because it is on its way out.
      expect(platform.buildCount, 1);
      expect(invalidated, isEmpty);
      expect(created, hasLength(1));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Android keeps pause-resume when recreation is requested', (
    tester,
  ) async {
    final visibleTab = VisibleTab(2);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2, recreateOnReturn: true),
      ),
    );

    visibleTab.value = 0;
    await tester.pump();
    visibleTab.value = 2;
    await tester.pump();

    expect(platform.buildCount, 1);
    expect(platform.paused, [true, false]);
  });

  testWidgets('flapping between tabs pauses exactly once per transition', (
    tester,
  ) async {
    final visibleTab = VisibleTab(0);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    visibleTab.value = 2;
    await tester.pump();
    visibleTab.value = 2; // Same value — no transition.
    await tester.pump();
    visibleTab.value = 5;
    await tester.pump();
    expect(platform.paused, [true, false, true]);
  });

  testWidgets('no tabIndex means no tab can hide the map', (tester) async {
    final visibleTab = VisibleTab(0);
    await pump(
      tester,
      VisibleTabScope(visibleTab: visibleTab, child: const BaseMap()),
    );
    visibleTab.value = 2;
    await tester.pump();
    expect(platform.paused, isEmpty);
  });

  testWidgets('no VisibleTabScope (outside the shell) means no tab test', (
    tester,
  ) async {
    await pump(tester, const BaseMap(tabIndex: 2));
    expect(platform.paused, isEmpty);
  });

  testWidgets('forwards native map idle', (tester) async {
    var idleCount = 0;
    await pump(tester, BaseMap(onMapIdle: () => idleCount++));

    platform.onMapIdlePlatform(null);

    expect(idleCount, 1);
  });

  testWidgets('a page pushed over the shell pauses the visible tab', (
    tester,
  ) async {
    final visibleTab = VisibleTab(2);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    expect(platform.paused, isEmpty, reason: 'on screen at birth');

    // What a full-screen route does: the branch index never moves, so only the
    // shell flag can tell this map it is no longer being looked at.
    visibleTab.shellOnTop = false;
    await tester.pump();
    expect(platform.paused, [true]);

    visibleTab.shellOnTop = true;
    await tester.pump();
    expect(platform.paused, [true, false], reason: 'popped back to the map');
  });

  testWidgets('a covered map stays paused across a tab switch', (tester) async {
    final visibleTab = VisibleTab(2);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    visibleTab.shellOnTop = false;
    await tester.pump();
    visibleTab.value = 0; // hidden two ways over; still just the one pause
    await tester.pump();
    expect(platform.paused, [true]);
  });

  testWidgets('backgrounding pauses a map the shell cannot reach', (
    tester,
  ) async {
    // No scope at all: the native render loop is the whole reason this matters,
    // since it keeps drawing after Flutter stops producing frames.
    await pump(tester, const BaseMap());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(platform.paused, [true]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(platform.paused, [true, false]);
  });

  testWidgets('inactive keeps rendering — the map is still on screen', (
    tester,
  ) async {
    await pump(tester, const BaseMap());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(platform.paused, isEmpty);
  });

  testWidgets('a backgrounded hidden tab does not resume on foreground', (
    tester,
  ) async {
    final visibleTab = VisibleTab(0);
    await pump(
      tester,
      VisibleTabScope(
        visibleTab: visibleTab,
        child: const BaseMap(tabIndex: 2),
      ),
    );
    expect(platform.paused, [true], reason: 'hidden tab');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(platform.paused, [true], reason: 'still the wrong tab to draw');
  });

  // The home sheet dragged fully open over its backdrop: the tab is selected
  // and the app is in the foreground, and the map still cannot be seen.
  group('occluded', () {
    /// A map whose `occluded` the test flips, the way its owner would — by
    /// rebuilding the widget, never by remounting it.
    Future<ValueNotifier<bool>> pumpOccludable(
      WidgetTester tester, {
      VisibleTab? visibleTab,
      int? tabIndex,
      bool occluded = false,
    }) async {
      platform.oneView = true;
      final notifier = ValueNotifier<bool>(occluded);
      addTearDown(notifier.dispose);
      Widget map = ValueListenableBuilder<bool>(
        valueListenable: notifier,
        builder: (_, value, _) => BaseMap(tabIndex: tabIndex, occluded: value),
      );
      if (visibleTab != null) {
        map = VisibleTabScope(visibleTab: visibleTab, child: map);
      }
      await pump(tester, map);
      return notifier;
    }

    testWidgets(
      'pauses while covered and resumes the same view when uncovered',
      (tester) async {
        final occluded = await pumpOccludable(tester);
        expect(platform.paused, isEmpty, reason: 'in view at birth');

        occluded.value = true;
        await tester.pump();
        expect(platform.paused, [true]);

        occluded.value = false;
        await tester.pump();
        expect(platform.paused, [true, false]);
        expect(
          platform.buildCount,
          1,
          reason: 'covering never remounts the map',
        );
      },
    );

    testWidgets('a map born covered pauses once its controller is up', (
      tester,
    ) async {
      await pumpOccludable(tester, occluded: true);
      expect(platform.paused, [true]);
    });

    testWidgets('is one more reason to pause, not a second switch', (
      tester,
    ) async {
      final visibleTab = VisibleTab(2);
      final occluded = await pumpOccludable(
        tester,
        visibleTab: visibleTab,
        tabIndex: 2,
      );

      occluded.value = true;
      await tester.pump();
      expect(platform.paused, [true]);

      visibleTab.value = 0;
      await tester.pump();
      expect(platform.paused, [true], reason: 'hidden two ways, paused once');

      // Uncovered while its tab is away: still nobody looking at it.
      occluded.value = false;
      await tester.pump();
      expect(platform.paused, [true]);

      visibleTab.value = 2;
      await tester.pump();
      expect(platform.paused, [true, false]);
    });

    testWidgets('a covered map does not resume with its tab', (tester) async {
      final visibleTab = VisibleTab(0);
      final occluded = await pumpOccludable(
        tester,
        visibleTab: visibleTab,
        tabIndex: 2,
        occluded: true,
      );
      expect(platform.paused, [true]);

      visibleTab.value = 2;
      await tester.pump();
      expect(platform.paused, [true], reason: 'on its tab, still covered');

      occluded.value = false;
      await tester.pump();
      expect(platform.paused, [true, false]);
    });

    testWidgets('a covered map does not resume with the app', (tester) async {
      final occluded = await pumpOccludable(tester);
      occluded.value = true;
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(platform.paused, [true], reason: 'foreground, still covered');

      occluded.value = false;
      await tester.pump();
      expect(platform.paused, [true, false]);
    });

    testWidgets('a failed resume from cover does not rebuild a covered map', (
      tester,
    ) async {
      // The iOS recovery recreates the native view when a resume fails — but
      // only for a map that is still meant to be on screen by the time the
      // failure comes back.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        platform.oneView = true;
        final occluded = ValueNotifier<bool>(true);
        addTearDown(occluded.dispose);
        final invalidated = <MapLibreMapController>[];
        final gate = Completer<void>();
        platform
          ..resumeError = StateError('native renderer did not resume')
          ..resumeGate = gate;
        await pump(
          tester,
          ValueListenableBuilder<bool>(
            valueListenable: occluded,
            builder: (_, value, _) => BaseMap(
              occluded: value,
              recreateOnReturn: true,
              onMapInvalidated: invalidated.add,
            ),
          ),
        );
        expect(platform.paused, [true]);

        // Uncovered, then covered again before the failed resume reports back.
        occluded.value = false;
        await tester.pump();
        occluded.value = true;
        await tester.pump();
        gate.complete();
        await tester.pump();
        await tester.pump();

        expect(platform.paused, [true, false, true]);
        expect(invalidated, isEmpty);
        expect(platform.buildCount, 1);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
