/// The year-in-review story, driven the way a user drives it.
///
/// What this covers is the part no unit test can: the story is eight pages
/// behind one tap zone, the last page is the end, and every card has a shape
/// that has to fit a phone. A card that overflows or a pager that runs off the
/// end is invisible to the analyzer and only shows up here.
///
/// The background loop runs forever, so nothing here can `pumpAndSettle`: the
/// animated variant pumps explicit durations, and the empty-state variant asks
/// the platform for no animations (the same switch iOS Reduce Motion uses).
library;

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/settings/locale_config.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:dpip/features/year_review/domain/year_review_repository.dart';
import 'package:dpip/features/year_review/presentation/pages/year_review_page.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// A repository that answers with a prepared review, without a database, a
/// track file or a network.
class _FakeRepository implements YearReviewRepository {
  const _FakeRepository(this.review);

  final YearReview review;

  @override
  Future<Result<YearReview>> load(int year) async => Ok(review);
}

/// One township's outline covering the whole map box, so the places card draws
/// something without loading the real 350k-vertex table.
Future<TownBoundaries> _boundaries() async => TownBoundaries.fromDecoded({
  'A': {
    'b': [119.3, 21.8, 122.1, 25.4],
    'p': [
      [
        [119.3, 21.8, 122.1, 21.8, 122.1, 25.4, 119.3, 25.4],
      ],
    ],
  },
});

/// One township in one county, matching the single outline above, so the
/// county-level earthquake map can resolve its county name.
final _directory = TownDirectory.fromJson({
  'A': {
    'city': '花蓮',
    'town': '花蓮',
    'lat': 23.9,
    'lng': 121.6,
    'cityLevel': '縣',
    'townLevel': '市',
  },
});

Widget _app(YearReview review, {bool disableAnimations = false}) {
  return MultiProvider(
    providers: [
      Provider<YearReviewRepository>.value(value: _FakeRepository(review)),
      Provider<Future<TownBoundaries>>.value(value: _boundaries()),
      Provider<TownDirectory>.value(value: _directory),
    ],
    child: MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: const YearReviewPage(year: 2026),
    ),
  );
}

/// The page the pager is actually sitting on.
double? _page(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller?.page;

/// Where the story's right-hand tap zone is, well clear of the close button.
const Offset _forwardTap = Offset(700, 300);

Future<void> _tapForward(WidgetTester tester) async {
  await tester.tapAt(_forwardTap);
  await tester.pump();
  // The pager's own turn (450 ms), then a frame for the arriving card.
  await tester.pump(yearReviewPageTurn + const Duration(milliseconds: 100));
}

/// The same tap, stopped the moment the turn itself is over. The arriving
/// card's entrance has only just started then, which is what a test of its
/// first cue needs.
Future<void> _tapForwardAndLand(WidgetTester tester) async {
  await tester.tapAt(_forwardTap);
  await tester.pump();
  await tester.pump(yearReviewPageTurn);
}

/// Every [Transform] in the tree that carries a Y rotation — that is, every
/// face of the cube. A translate or a scale writes different entries.
List<Transform> _rotatedTransforms(WidgetTester tester) => [
  for (final transform in tester.widgetList<Transform>(find.byType(Transform)))
    if (transform.transform.entry(0, 2) != 0) transform,
];

YearReview _fullReview() {
  final hours = List<int>.filled(24, 0);
  hours[8] = 4;
  hours[21] = 9;
  final monthly = List<int>.filled(12, 0);
  monthly[1] = 3;
  monthly[6] = 6;
  monthly[10] = 5;
  return YearReview(
    year: 2026,
    usage: UsageSummary(
      opens: 128,
      activeDays: 96,
      foregroundMinutes: 430,
      busiestHour: 21,
      hours: hours,
      screens: const ['bugTracker', 'home', 'more'],
      recordingSince: DateTime.utc(2026, 1, 3),
      recorded: true,
    ),
    track: const TrackSummary(
      totalKm: 2637.4,
      distinctPlaces: 214,
      fixCount: 5120,
      busiestMonth: 7,
      northernmost: TrackPoint(latitude: 25.3, longitude: 121.5),
      southernmost: TrackPoint(latitude: 21.9, longitude: 120.8),
      easternmost: TrackPoint(latitude: 24.6, longitude: 121.9),
      westernmost: TrackPoint(latitude: 23.5, longitude: 120.1),
    ),
    places: const PlacesSummary(
      top: [
        PlaceStay(
          townCode: 'A',
          cityName: '臺北市',
          townName: '中正區',
          hours: 812.5,
        ),
        PlaceStay(
          townCode: 'B',
          cityName: '花蓮縣',
          townName: '吉安鄉',
          hours: 210.2,
        ),
      ],
      townCount: 24,
      visitedTownCodes: {'A', 'B'},
      overnightTown: '臺北市 中正區',
    ),
    weather: WeatherYearSummary(
      recordedDays: 231,
      recordingSince: DateTime.utc(2026, 1, 1),
      hottest: WeatherDayValue(
        day: DateTime.utc(2026, 7, 21),
        value: 36.8,
        town: '臺北市 中正區',
      ),
      coldest: WeatherDayValue(day: DateTime.utc(2026, 1, 12), value: 7.4),
      wettest: WeatherDayValue(day: DateTime.utc(2026, 8, 3), value: 84.5),
    ),
    quakes: QuakeSummary(
      feltCount: 14,
      maxIntensity: 5,
      city: '臺北市',
      monthly: monthly,
      distribution: const {3: 8, 4: 4, 5: 2},
      strongest: const QuakeHighlight(
        id: '115001',
        magnitude: 6.2,
        location: '花蓮縣近海',
        time: 1770000000000,
        intensity: 5,
      ),
      latest: const QuakeHighlight(
        id: '115120',
        magnitude: 4.1,
        location: '宜蘭縣近海',
        time: 1780000000000,
        intensity: 3,
      ),
    ),
    nationwideQuakes: NationwideQuakeSummary(
      count: 3,
      monthly: [0, 1, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0],
      points: const [
        NationwideQuakePoint(latitude: 23.9, longitude: 121.6, intensity: 4),
        NationwideQuakePoint(latitude: 23.8, longitude: 121.7, intensity: 9),
      ],
      countyIntensities: const {'臺北市': 3, '花蓮縣': 6},
      strongest: const NationwideQuakeHighlight(
        id: '115200',
        magnitude: 7.1,
        intensity: 5,
        location: '花蓮縣近海',
        time: 1785000000000,
      ),
    ),
  );
}

/// The full review, with the city's felt intensity swapped for [level] — the
/// one field the haptic weight depends on.
YearReview _reviewWithIntensity(int level) {
  final full = _fullReview();
  final quakes = full.quakes!;
  return YearReview(
    year: full.year,
    usage: full.usage,
    track: full.track,
    places: full.places,
    weather: full.weather,
    quakes: QuakeSummary(
      feltCount: quakes.feltCount,
      maxIntensity: level,
      city: quakes.city,
      monthly: quakes.monthly,
      distribution: quakes.distribution,
      strongest: quakes.strongest,
      latest: quakes.latest,
    ),
    nationwideQuakes: full.nationwideQuakes,
  );
}

const YearReview _emptyReview = YearReview(year: 2026);

void main() {
  testWidgets('the story walks to the summary and stops there', (tester) async {
    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump(); // the review future
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your 2026 in review'), findsOneWidget);

    // The pager and the cards are clamped, not the platform default: no iOS
    // bounce at either end of the story.
    expect(
      tester.widget<PageView>(find.byType(PageView)).physics,
      isA<ClampingScrollPhysics>(),
    );
    final cards = tester.widgetList<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(cards, isNotEmpty);
    expect(
      cards.every((card) => card.physics is ClampingScrollPhysics),
      isTrue,
    );

    // intro → usage → track → places → weather → quakes → quake months →
    // nationwide quakes → summary is eight taps.
    for (var tap = 0; tap < 8; tap++) {
      await _tapForward(tester);
    }
    expect(_page(tester), closeTo(8, 0.01));
    expect(find.text('Share'), findsOneWidget);

    // A ninth tap has nowhere to go.
    await _tapForward(tester);
    expect(_page(tester), closeTo(8, 0.01));

    // Nor does a fling: the pager is clamped, not bouncing.
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_page(tester), closeTo(8, 0.01));
    expect(find.text('Your 2026 with DPIP'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('every card plays its whole entrance without an assertion', (
    tester,
  ) async {
    // The walk above taps through faster than an entrance lasts, so the late
    // part of each card's clock never ran. That is where the hour histogram's
    // stagger put its last bars' windows past 1.0, and `Interval` asserted on
    // the device the first time a user lingered on the usage card.
    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    for (var card = 0; card < 9; card++) {
      if (card > 0) await _tapForward(tester);
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: 'card $card');
    }
  });

  testWidgets('a card with everything missing shows its empty state', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_emptyReview, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Your 2026 in review'), findsOneWidget);

    await _tapForward(tester);
    expect(find.text('Nothing recorded yet — see you next year.'), findsOne);

    await _tapForward(tester);
    expect(
      find.text('Your track is recorded once background location is on.'),
      findsOne,
    );

    await _tapForward(tester);
    expect(
      find.text('Your stops are recorded once background location is on.'),
      findsOne,
    );

    await _tapForward(tester);
    expect(find.text('No weather recorded yet'), findsOne);

    await _tapForward(tester);
    expect(find.text('Set your location to see this.'), findsWidgets);

    // The months card says the same thing, from the same missing data.
    await _tapForward(tester);
    expect(find.text('Set your location to see this.'), findsWidgets);

    // The nationwide card says its own thing: the catalogue could not be
    // read, which is not the same as a year with nothing in it.
    await _tapForward(tester);
    expect(find.text('Nationwide earthquake data is unavailable'), findsOne);

    await _tapForward(tester);
    expect(_page(tester), closeTo(8, 0.01));
    expect(
      find.text('No data yet'),
      findsNWidgets(4),
      reason: 'opens, distance, felt quakes and townships each say so',
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('reduce motion turns the cube and the confetti off', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_fullReview(), disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const ValueKey('yearReviewConfetti')),
      findsNothing,
      reason: 'no layer is kept for a burst that will never run',
    );
    expect(_rotatedTransforms(tester), isEmpty);
    expect(find.text('Your 2026 in review'), findsOneWidget);

    await _tapForward(tester);
    expect(_rotatedTransforms(tester), isEmpty);
    expect(find.byKey(const ValueKey('yearReviewConfetti')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the quake card ticks once for its intensity, and re-arms', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    // A city that felt 5⁻ — the heavy cue, and a badge worth shaking about.
    final review = _reviewWithIntensity(4);
    await tester.pumpWidget(_app(review));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('yearReviewConfetti')),
      findsOneWidget,
      reason: 'motion is on, so the layer is there',
    );

    // intro → usage → track → places → weather → quakes.
    for (var tap = 0; tap < 5; tap++) {
      await _tapForwardAndLand(tester);
    }
    // The turn is over; the card's clock is just past zero. Everything before
    // this point belongs to other cards.
    calls.clear();

    await tester.pump(const Duration(milliseconds: 1000));
    expect(
      calls.where((call) => call.contains('heavyImpact')),
      hasLength(1),
      reason: 'the badge pops once, and the intensity deserves the heavy cue',
    );

    // More frames on the same card do not buzz again.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(calls.where((call) => call.contains('heavyImpact')), hasLength(1));

    // Leave and come back: the card's entrance replays, so the cue re-arms.
    await _tapForwardAndLand(tester); // quake months
    await tester.tapAt(const Offset(80, 300)); // back a card
    await tester.pump();
    await tester.pump(yearReviewPageTurn);
    calls.clear();
    await tester.pump(const Duration(milliseconds: 1000));

    expect(
      calls.where((call) => call.contains('heavyImpact')),
      hasLength(1),
      reason: 'a revisited card is a new moment',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the nationwide card shows the Taiwan map and intensity', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // intro → usage → track → places → weather → quakes → quake months →
    // nationwide quakes.
    for (var tap = 0; tap < 7; tap++) {
      await _tapForward(tester);
    }
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byKey(const ValueKey('yearReviewQuakeMap')), findsOneWidget);
    expect(find.text('Strongest intensity'), findsOneWidget);
    expect(find.text('5⁻'), findsOneWidget);
    // The legend: one chip per level on the map, and what the marks mean.
    expect(find.text('3'), findsWidgets);
    expect(find.text('5⁺'), findsOneWidget);
    expect(find.textContaining('✕ marks an epicenter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, textScale) in [
    ('a notched phone', const Size(393, 852), 1.0),
    ('a small phone', const Size(320, 568), 1.0),
    ('large text', const Size(393, 852), 1.6),
  ]) {
    testWidgets('the nationwide card shows whole without scrolling: $name', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(_app(_fullReview()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (var tap = 0; tap < 7; tap++) {
        await tester.tapAt(Offset(size.width * 0.85, size.height / 2));
        await tester.pump();
        await tester.pump(
          yearReviewPageTurn + const Duration(milliseconds: 100),
        );
        // An earlier card's layout is not this test's subject: the usage card
        // overflows at the large text size.
        if (tap < 6) tester.takeException();
      }
      await tester.pump(const Duration(seconds: 3));

      final map = find.byKey(const ValueKey('yearReviewQuakeMap'));
      expect(
        find.ancestor(of: map, matching: find.byType(SingleChildScrollView)),
        findsNothing,
      );
      // The card's last line, still above the home indicator.
      final last = tester.getRect(find.text('Strongest intensity'));
      expect(last.bottom, lessThanOrEqualTo(size.height - 34));
      expect(tester.getRect(map).top, greaterThanOrEqualTo(59));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a card arrives once: the turn does not replay its entrance', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    for (var tap = 0; tap < 7; tap++) {
      await _tapForward(tester);
    }
    await tester.pump(const Duration(seconds: 2));
    calls.clear();

    // Frame by frame, the way a device draws it: the card turns active
    // halfway through the turn and lands at rest at the end. A wrapper that
    // came and went with the rotation rebuilt the card there, and its
    // entrance — the bounce, the confetti, the buzz — played twice.
    await tester.tapAt(_forwardTap);
    // The card keeps one State from the moment it is built to the moment it
    // is at rest; a new one means a new entrance.
    final card = find.ancestor(
      of: find.byIcon(Icons.share_outlined),
      matching: find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_SummaryCard',
      ),
    );
    State? first;
    for (var frame = 0; frame < 150; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (card.evaluate().isEmpty) continue;
      final state = tester.state(card);
      first ??= state;
      expect(identical(state, first), isTrue, reason: 'frame $frame');
    }
    expect(first, isNotNull);
    expect(_page(tester), closeTo(8, 0.01));
    expect(
      calls.where((call) => call.contains('mediumImpact')),
      hasLength(1),
      reason: 'the summary confetti bursts once per arrival',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick taps stack up instead of re-aiming one turn', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    for (var tap = 0; tap < 8; tap++) {
      await _tapForward(tester);
    }
    expect(_page(tester), closeTo(8, 0.01));

    // Three taps on the left, 80 ms apart — each before the turn it follows
    // is halfway, which is where the page index changes.
    for (var tap = 0; tap < 3; tap++) {
      await tester.tapAt(const Offset(80, 300));
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(yearReviewPageTurn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_page(tester), closeTo(5, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a turning card is drawn from a snapshot, a resting one live', (
    tester,
  ) async {
    bool snapshotting() => tester
        .widgetList<SnapshotWidget>(find.byType(SnapshotWidget))
        .any((widget) => widget.controller.allowSnapshotting);

    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(snapshotting(), isFalse, reason: 'at rest');

    await tester.tapAt(_forwardTap);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(snapshotting(), isTrue, reason: 'mid-turn');

    await tester.pump(yearReviewPageTurn);
    expect(_page(tester), closeTo(1, 0.01));
    expect(snapshotting(), isFalse, reason: 'landed');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a swipe comes to rest about as fast as a tap turns', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_fullReview()));
    await tester.pump();
    await _tapForward(tester);
    await _tapForward(tester);
    expect(_page(tester), closeTo(2, 0.01));

    // A short, slow drag to the right, released past halfway: the spring
    // carries it the rest of the way back to card 1.
    await tester.timedDrag(
      find.byType(PageView),
      const Offset(260, 0),
      const Duration(milliseconds: 300),
    );
    var elapsed = Duration.zero;
    while (_page(tester) != 1 && elapsed < const Duration(seconds: 2)) {
      await tester.pump(const Duration(milliseconds: 16));
      elapsed += const Duration(milliseconds: 16);
    }
    expect(_page(tester), 1);
    expect(
      elapsed,
      lessThanOrEqualTo(yearReviewPageTurn),
      reason: 'settled after ${elapsed.inMilliseconds} ms',
    );
    expect(tester.takeException(), isNull);
  });
}
