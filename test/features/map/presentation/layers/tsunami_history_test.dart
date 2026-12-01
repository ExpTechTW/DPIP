import 'dart:async';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/features/map/presentation/layers/tsunami_layer.dart';
import 'package:dpip/features/map/presentation/widgets/tsunami_panel.dart';
import 'package:dpip/features/tsunami/domain/tsunami_report.dart';
import 'package:dpip/features/tsunami/domain/tsunami_repository.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../raster_timeline_harness.dart';

final _sent = DateTime.utc(2026, 10, 5);

TsunamiBulletin _bulletin(String id, int number, DateTime sent) =>
    TsunamiBulletin(
      id: id,
      number: number,
      report: 'Report 1',
      type: 'warning',
      sent: sent.millisecondsSinceEpoch,
    );

class _Repo implements TsunamiRepository {
  _Repo(this.rows);

  List<TsunamiBulletin> rows;
  final fetched = <String>[];

  @override
  Future<Result<List<TsunamiBulletin>>> bulletins() async => Ok(
    List<TsunamiBulletin>.of(rows)..sort((a, b) => b.sent.compareTo(a.sent)),
  );

  @override
  Future<Result<TsunamiReport>> report(String id) async {
    fetched.add(id);
    final row = rows.firstWhere((item) => item.id == id);
    return Ok(
      TsunamiReport(
        id: id,
        sent: row.sent,
        msgType: 'Issue',
        report: row.report,
        type: row.type,
        content: 'Bulletin $id',
        earthquake: TsunamiEarthquake(
          time: row.sent,
          longitude: 121,
          latitude: 24,
          location: 'Taiwan',
          depth: 10,
          magnitude: 7,
        ),
        predictions: const [],
        observations: const [],
      ),
    );
  }
}

/// A repository whose detail (or index) fetch can be held open, so a test can
/// look at what the sheet shows while one is still in the air.
class _SlowRepo extends _Repo {
  _SlowRepo(super.rows, {this.slowDetail, this.slowIndex = false});

  final String? slowDetail;
  final bool slowIndex;
  final gate = Completer<void>();

  @override
  Future<Result<List<TsunamiBulletin>>> bulletins() async {
    if (slowIndex) await gate.future;
    return super.bulletins();
  }

  @override
  Future<Result<TsunamiReport>> report(String id) async {
    if (id == slowDetail) await gate.future;
    return super.report(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seven days hides current without fetching historical detail', (
    tester,
  ) async {
    final repo = _Repo([_bulletin('old', 1, _sent)]);
    final layer = TsunamiMapLayer(
      repo,
      now: () => _sent.add(const Duration(days: 7)),
    );
    await layer.load();
    expect(layer.currentEvent, isNull);
    expect(layer.report, isNull);
    expect(layer.bulletins.value, isEmpty);
    expect(layer.historyEvents.single.id, 'old');
    expect(repo.fetched, isEmpty);
    await layer.clear(RecordingMapController());
  });

  testWidgets('latest report determines age; whole event remains browsable', (
    tester,
  ) async {
    final repo = _Repo([
      _bulletin('first', 2, _sent.subtract(const Duration(days: 8))),
      _bulletin('old', 1, _sent.subtract(const Duration(days: 20))),
      _bulletin('latest', 2, _sent),
    ]);
    final layer = TsunamiMapLayer(
      repo,
      now: () => _sent
          .add(const Duration(days: 7))
          .subtract(const Duration(milliseconds: 1)),
    );
    await layer.load();
    expect(layer.currentEvent?.id, 'latest');
    expect(layer.bulletins.value.map((e) => e.id), ['latest', 'first']);
    expect(layer.historyEvents.map((e) => e.id), ['old']);
    await layer.selectBulletin('first');
    expect(layer.report?.id, 'first');
    expect(layer.currentEvent?.id, 'latest');
    await layer.selectEvent(1);
    expect(layer.report?.id, 'old');
    await layer.load();
    expect(
      layer.report?.id,
      'old',
      reason: 'reload preserves history selection',
    );
    await layer.selectEvent(null);
    expect(layer.report?.id, 'latest');
    await layer.clear(RecordingMapController());
  });

  testWidgets(
    'open layer expires automatically and returns from history empty',
    (tester) async {
      var now = _sent
          .add(const Duration(days: 7))
          .subtract(const Duration(seconds: 1));
      final repo = _Repo([_bulletin('latest', 2, _sent)]);
      final map = RecordingMapController();
      final layer = TsunamiMapLayer(repo, now: () => now);
      await layer.load();
      expect(layer.report?.id, 'latest');
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(layer.report, isNull);
      expect(layer.bulletins.value, isEmpty);
      expect(layer.historyEvents.single.id, 'latest');
      await layer.selectEvent(2);
      expect(layer.report?.id, 'latest');
      await layer.selectEvent(null);
      expect(layer.report, isNull);
      await layer.clear(map);
    },
  );

  testWidgets(
    'history dropdown selects between events and returns to current',
    (tester) async {
      final layer = TsunamiMapLayer(
        _Repo([
          _bulletin('old', 1, _sent),
          _bulletin('older', 2, _sent.subtract(const Duration(days: 1))),
        ]),
        now: () => _sent.add(const Duration(days: 8)),
      );
      await layer.load();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(body: TsunamiPanel(layer: layer)),
        ),
      );
      await tester.pumpAndSettle();
      // Both events are past seven days, so Current is empty for a reason that
      // is not an all-clear and the sheet must say so.
      expect(find.text('No tsunami event in the last 7 days'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.byType(PopupMenuButton<int>), findsNothing);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuButton<int>), findsOneWidget);
      expect(find.text('No tsunami event in the last 7 days'), findsNothing);
      expect(layer.viewingHistory.value, isTrue);
      // Opening History lands on its newest event instead of a blank sheet.
      expect(layer.selectedEvent.value, 1);
      expect(layer.report?.id, 'old');
      await tester.drag(
        find.byType(DraggableScrollableSheet),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(PopupMenuButton<int>));
      await tester.pumpAndSettle();
      final trigger = find.byType(PopupMenuButton<int>);
      final triggerBottom = tester.getBottomLeft(trigger).dy;
      expect(
        tester.widget<PopupMenuButton<int>>(trigger).position,
        PopupMenuPosition.under,
      );
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final newest = find.widgetWithText(
        CheckedPopupMenuItem<int>,
        '2026/10/05 08:00',
      );
      expect(tester.getTopLeft(newest).dy, greaterThanOrEqualTo(triggerBottom));
      expect(find.text('2026/10/05 08:00'), findsNWidgets(2));
      expect(find.text('2026/10/04 08:00'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<int>, '2026/10/04 08:00'),
      );
      await tester.pumpAndSettle();
      expect(layer.selectedEvent.value, 2);
      expect(layer.report?.id, 'older');
      await tester.ensureVisible(find.text('Current'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Current'));
      await tester.pumpAndSettle();
      expect(layer.viewingHistory.value, isFalse);
      expect(layer.report, isNull);
      expect(find.byType(PopupMenuButton<int>), findsNothing);
      expect(find.text('No tsunami event in the last 7 days'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await layer.clear(RecordingMapController());
    },
  );

  testWidgets('an event switch drops the old bulletin while the new one loads', (
    tester,
  ) async {
    // `b` is the history event, and its detail is held open: the sheet must not
    // keep showing `a`'s bulletin under the pills that now say `b`.
    final repo = _SlowRepo([
      _bulletin('a', 1, _sent),
      _bulletin('b', 2, _sent.subtract(const Duration(days: 2))),
    ], slowDetail: 'b');
    final layer = TsunamiMapLayer(
      repo,
      now: () => _sent.add(const Duration(days: 1)),
    );
    await layer.load();
    expect(layer.report?.id, 'a');
    final switching = layer.selectEvent(2);
    await tester.pump();
    expect(layer.state.value, isNull, reason: 'loading, not the old report');
    repo.gate.complete();
    await switching;
    expect(layer.report?.id, 'b');
    await layer.clear(RecordingMapController());
  });

  testWidgets('a load finishing after clear cannot resurrect the layer', (
    tester,
  ) async {
    final repo = _SlowRepo([_bulletin('a', 1, _sent)], slowIndex: true);
    final layer = TsunamiMapLayer(repo, now: () => _sent);
    final loading = layer.load();
    await layer.clear(RecordingMapController());
    repo.gate.complete();
    await loading;
    expect(layer.events.value, isEmpty);
    expect(layer.bulletins.value, isEmpty);
    expect(layer.state.value, isNull);
  });

  testWidgets('history with no past events explains itself', (tester) async {
    final layer = TsunamiMapLayer(
      _Repo([_bulletin('current', 1, _sent)]),
      now: () => _sent,
    );
    await layer.load();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: TsunamiPanel(layer: layer)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('No past tsunami events'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await layer.clear(RecordingMapController());
  });
}
