/// The sheet is where the track layer says what it is: the local-only notice
/// at rest, the empty state that leads to the grant, the range picker, and the
/// chronological timeline.
library;

import 'package:dpip/core/settings/locale_config.dart';

import 'dart:io';

import 'package:dpip/core/geo/location_track.dart';
import 'package:dpip/core/geo/track_timeline.dart';
import 'package:dpip/core/platform/background_location.dart';
import 'package:dpip/features/map/presentation/layers/location_track_layer.dart';
import 'package:dpip/features/map/presentation/widgets/location_track_sheet.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/navigation/app_routes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/geo/location_track_fixture.dart';
import '../../raster_timeline_harness.dart';

/// 2026-10-16 03:00 UTC — 11:00 in Taipei.
final _now = DateTime.utc(2026, 10, 16, 3);

List<(int, double, double)> _walk(Duration ago, {int count = 10}) {
  final start = _now.subtract(ago).millisecondsSinceEpoch ~/ 1000;
  return [
    for (var i = 0; i < count; i++)
      (start + i * 60, 25.0330 + i * 0.0003, 121.5654 + i * 0.0002),
  ];
}

void main() {
  late Directory dir;
  late String path;
  late BackgroundLocationService service;
  late AppLocalizations l10n;
  const channel = MethodChannel('test/background_location_sheet');

  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  setUp(() {
    dir = Directory.systemTemp.createTempSync('location_track_sheet_test');
    path = '${dir.path}/location_track.db';
    service = BackgroundLocationService(
      platform: 0,
      version: 'test',
      channel: channel,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  LocationTrackMapLayer makeLayer() => LocationTrackMapLayer(
    service,
    open: () async => LocationTrack.at(path),
    now: () => _now,
  );

  /// Lets the layer's database and isolate work finish: real time for the I/O,
  /// a pump for the callbacks it schedules back into the test zone.
  Future<void> drain(WidgetTester tester, LocationTrackMapLayer layer) async {
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (!layer.busy.value) return;
    }
    fail('the layer never finished loading');
  }

  Future<void> pumpSheet(
    WidgetTester tester,
    LocationTrackMapLayer layer, {
    Size size = const Size(400, 900),
    double navBar = 0,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: MediaQuery(
              // What the shell's `extendBody` hands the map: the navigation
              // bar's height as bottom padding, over the bottom of the map.
              data: MediaQuery.of(context).copyWith(
                padding: EdgeInsets.only(bottom: navBar),
                textScaler: TextScaler.linear(textScale),
              ),
              child: Stack(
                children: [
                  Positioned.fill(child: LocationTrackSheet(layer: layer)),
                ],
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.permissionsPath,
          name: AppRoutes.permissions,
          builder: (_, _) => const Scaffold(body: Text('permission check')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    // Two frames: the peek is measured after the first one.
    await tester.pump();
    await tester.pump();
  }

  Future<void> expandSheet(WidgetTester tester) async {
    await tester.drag(
      find.text(l10n.mapLayerLocationTrack),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
  }

  Future<void> closeLayer(WidgetTester tester, LocationTrackMapLayer layer) =>
      tester.runAsync(() => layer.clear(RecordingMapController()));

  testWidgets('nothing recorded: how recording starts, and the way there', (
    tester,
  ) async {
    final layer = makeLayer();
    await tester.runAsync(layer.refresh);
    await pumpSheet(tester, layer);
    await expandSheet(tester);

    expect(find.text(l10n.locationTrackEmpty), findsOneWidget);
    expect(find.text(l10n.locationTrackEmptyBody), findsOneWidget);
    // The notice says what will happen to the data before there is any.
    expect(find.text(l10n.locationTrackLocalOnly), findsOneWidget);
    // No range to pick and nothing to clear when nothing was recorded.
    expect(find.text(l10n.locationTrackRangeAll), findsNothing);
    expect(find.text(l10n.locationTrackClear), findsNothing);

    await tester.tap(find.text(l10n.permissionsTitle));
    await tester.pumpAndSettle();
    expect(find.text('permission check'), findsOneWidget);
  });

  testWidgets('recorded: pills pick the window without storage or clear UI', (
    tester,
  ) async {
    writeTrackFixture(path, [
      ..._walk(const Duration(days: 20)),
      ..._walk(const Duration(days: 3)),
    ]);
    final layer = makeLayer();
    await tester.runAsync(layer.refresh);
    await pumpSheet(tester, layer);
    await expandSheet(tester);

    expect(find.text(l10n.locationTrackLocalOnly), findsOneWidget);
    expect(find.text(l10n.locationTrackRangePoints('10')), findsOneWidget);
    expect(find.text(l10n.locationTrackStorage), findsNothing);
    expect(find.text(l10n.locationTrackClear), findsNothing);

    await tester.tap(find.text(l10n.locationTrackRangeMonth));
    expect(layer.range.value, TrackRange.month);
    await drain(tester, layer);
    expect(find.text(l10n.locationTrackRangePoints('20')), findsOneWidget);

    await closeLayer(tester, layer);
  });

  for (final (label, textScale) in [
    ('default text', 1.0),
    ('large text', 1.3),
  ]) {
    testWidgets('the local-only notice rests above the navigation bar '
        '($label)', (tester) async {
      writeTrackFixture(path, _walk(const Duration(hours: 1)));
      final layer = makeLayer();
      await tester.runAsync(layer.refresh);
      // A small phone, with the shell's navigation bar over the map.
      const height = 640.0;
      const navBar = 96.0;
      await pumpSheet(
        tester,
        layer,
        size: const Size(360, height),
        navBar: navBar,
        textScale: textScale,
      );

      final notice = tester.getRect(find.text(l10n.locationTrackLocalOnly));
      expect(notice.bottom, lessThanOrEqualTo(height - navBar));
      expect(layer.peekExtent, greaterThan(navBar / height));
      expect(layer.bottomChromeFraction, layer.peekExtent);
      await closeLayer(tester, layer);
    });
  }

  testWidgets(
    'timeline displays summary metrics, stays, trips, and day stepper',
    (tester) async {
      // 2026-10-16 03:00 UTC (11:00 Taipei): include an older fix on Oct 14 so
      // stepping back to Oct 15 is enabled and lands on an empty day.
      final start =
          _now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch ~/
          1000;
      final twoDaysAgo =
          _now.subtract(const Duration(days: 2)).millisecondsSinceEpoch ~/ 1000;
      writeTrackFixture(path, [
        (twoDaysAgo, 25.0330, 121.5654),
        // 30-min stay at 09:00–09:30 Taipei.
        (start, 25.0330, 121.5654),
        (start + 1800, 25.0330, 121.5654),
        // 10-min move ~2 km north.
        for (var i = 1; i <= 10; i++)
          (start + 1800 + i * 60, 25.0330 + i * 0.0018, 121.5654),
        // 20-min stay at destination.
        (start + 3600, 25.0510, 121.5654),
      ]);
      final layer = makeLayer();
      await tester.runAsync(layer.refresh);
      await pumpSheet(tester, layer);
      await expandSheet(tester);

      expect(find.text(l10n.locationTrackMetricDistance), findsOneWidget);
      expect(find.text(l10n.locationTrackMetricPlaces), findsOneWidget);
      expect(find.text(l10n.locationTrackMetricMoving), findsOneWidget);
      expect(find.text(l10n.locationTrackTimelineSection), findsOneWidget);
      expect(find.text(l10n.locationTrackStayLabel), findsAtLeastNWidgets(2));

      // Tapping a stay row selects it on the layer.
      await tester.tap(find.text(l10n.locationTrackStayLabel).first);
      await tester.pump();
      expect(layer.selectedEntryId.value, isNotNull);

      // Multi-day view hides the single-day `< Date >` stepper so it never
      // competes with the 7-day pill.
      expect(find.byTooltip(l10n.locationTrackPrevDay), findsNothing);

      // Switching to Today reveals the day stepper, and stepping back lands on
      // yesterday (empty) with the 7-day shortcut.
      await tester.tap(find.text(l10n.locationTrackRangeToday));
      await drain(tester, layer);
      await tester.pump();
      expect(find.byTooltip(l10n.locationTrackPrevDay), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.locationTrackPrevDay));
      await drain(tester, layer);
      await tester.pump();
      expect(layer.selectedDay.value, DateTime(2026, 10, 15));
      expect(find.text(l10n.locationTrackDayEmptyAction), findsOneWidget);

      await closeLayer(tester, layer);
    },
  );

  testWidgets('a long timeline builds only the rows near the viewport', (
    tester,
  ) async {
    final layer = makeLayer();
    layer.snapshot.value = LocationTrackSnapshot(
      recorded: true,
      range: TrackRange.week,
      fixes: 200,
      timeline: TrackTimeline(
        entries: [
          for (var i = 0; i < 200; i++)
            TrackStayEntry(
              TrackStay(
                id: 'stay-$i',
                startTime: _now.subtract(Duration(minutes: 30 * (200 - i))),
                endTime: _now.subtract(Duration(minutes: 30 * (199 - i))),
                latitude: 25.0330,
                longitude: 121.5654,
                fixes: 2,
              ),
            ),
        ],
        totalDistanceKm: 0,
        totalMovingDuration: Duration.zero,
        totalStayDuration: const Duration(hours: 100),
        stayCount: 200,
        tripCount: 0,
        activeDays: 5,
      ),
    );
    await pumpSheet(tester, layer);
    await expandSheet(tester);

    final rows = find.text(l10n.locationTrackStayLabel, skipOffstage: false);
    expect(rows, findsAtLeastNWidgets(5));
    expect(rows.evaluate().length, lessThan(40));

    // The end of the list is still the end of the oldest day: 07:00 on the
    // 12th to midnight is 34 half-hour stays, so its last one is the 34th.
    final position = tester
        .state<ScrollableState>(
          find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .position;
    for (var i = 0; i < 40; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    }
    await tester.tap(find.textContaining('23:30 – 00:00').last);
    await tester.pumpAndSettle();
    expect(layer.selectedEntryId.value, 'stay-33');
  });

  testWidgets(
    'overflow menu imports and merges a .csv.gz file with snackbar feedback',
    (tester) async {
      // Seed an existing point so the read-only SQLite pool opens inside
      // `runAsync` (outside FakeAsync), then merge a newer fix via the menu.
      writeTrackFixture(path, [(1760580000, 25.0300, 121.5600)]);
      final csvFile = File('${dir.path}/import.csv')
        ..writeAsStringSync('t,lat,lng\n1760583600,25.0330,121.5654\n');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'pickTrackFile') return csvFile.path;
        if (call.method == 'mergeTrack') {
          writeTrackFixture(path, [(1760583600, 25.0330, 121.5654)]);
          return {'added': 1, 'total': 2};
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      final layer = makeLayer();
      await tester.runAsync(layer.refresh);
      await pumpSheet(tester, layer);

      await tester.tap(find.byTooltip(l10n.locationTrackMoreActions));
      await tester.pumpAndSettle();
      expect(find.text(l10n.locationTrackExportCsvGz), findsOneWidget);
      expect(find.text(l10n.locationTrackImportMerge), findsOneWidget);

      await tester.tap(find.text(l10n.locationTrackImportMerge));
      // Let the popup close, pickTrackFile resolve, and the isolate merge run.
      for (var i = 0; i < 200; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find
            .text(l10n.locationTrackImportMerged('1', '2'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }

      expect(
        find.text(l10n.locationTrackImportMerged('1', '2')),
        findsOneWidget,
      );
      expect(layer.snapshot.value!.fixes, 2);

      await closeLayer(tester, layer);
    },
  );
}
