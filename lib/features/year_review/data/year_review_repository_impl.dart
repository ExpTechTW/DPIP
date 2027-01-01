/// Builds a year's review from what the device already knows: the usage table,
/// the native location track, the local weather days, and the report catalogue
/// for the earthquakes the user's city felt.
///
/// Nothing is uploaded and nothing new is recorded here: every source is read,
/// and the only computation is arithmetic. A section that cannot be built is
/// null in the review, never an error — the screen shows its own empty state for
/// it, because losing the network must not cost the user their own year.
library;

import 'dart:isolate';

import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/geo/location_track.dart';
import 'package:dpip/core/geo/town_boundaries.dart';
import 'package:dpip/core/geo/town_directory.dart';
import 'package:dpip/core/logging/log.dart';
import 'package:dpip/core/network/api_exception.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/core/storage/usage_store.dart';
import 'package:dpip/core/storage/weather_day_store.dart';
import 'package:dpip/features/earthquake/domain/partial_earthquake_report.dart';
import 'package:dpip/features/earthquake/domain/report_list_query.dart';
import 'package:dpip/features/earthquake/domain/report_repository.dart';
import 'package:dpip/features/year_review/domain/places_stats.dart';
import 'package:dpip/features/year_review/domain/track_stats.dart';
import 'package:dpip/features/year_review/domain/year_review.dart';
import 'package:dpip/features/year_review/domain/year_review_repository.dart';

/// One year, assembled from every local history plus the earthquake catalogue.
class YearReviewRepositoryImpl implements YearReviewRepository {
  /// [usage] and [weather] are this device's own histories, [reports] the
  /// earthquake feature's domain contract (not its implementation — a second
  /// datasource for the same endpoint would be a second answer), [city] the
  /// city the user's location resolves to, and [boundaries]/[towns] what turns
  /// a coordinate into a township name.
  YearReviewRepositoryImpl(
    this._usage,
    this._reports,
    this._city,
    this._weather,
    this._boundaries,
    this._towns,
  );

  final UsageStore _usage;
  final ReportRepository _reports;
  final Future<String?> Function() _city;
  final WeatherDayStore _weather;
  final Future<TownBoundaries> _boundaries;
  final TownDirectory _towns;

  /// Reports per page. The catalogue's default is far smaller, and a year of
  /// felt reports in a busy city does not fit in one page.
  static const int _pageSize = 100;

  /// The pagination stop: 20 pages is 2,000 reports, well past any year's felt
  /// count, and it keeps a server that answers every page with `_pageSize`
  /// rows from becoming an unbounded loop.
  static const int _maxPages = 20;

  @override
  Future<Result<YearReview>> load(int year) async {
    try {
      // Started together: the scan reads the track file on a background
      // isolate while the catalogue is asked over the network.
      final usage = _usageSummary(await _usage.year(year));
      final weather = _weatherSummary(await _weather.year(year));
      final scanFuture = _scan(year);
      final quakesFuture = _quakes(year);
      final nationwideFuture = _nationwideQuakes(year);
      final scan = await scanFuture;
      final places = await _places(scan);
      return Ok(
        YearReview(
          year: year,
          usage: usage,
          track: scan?.track,
          places: places,
          weather: weather,
          quakes: await quakesFuture,
          nationwideQuakes: await nationwideFuture,
        ),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'assembling the $year review');
      return Err(mapException(error));
    }
  }

  /// The usage section, or null when this device has never recorded anything.
  UsageSummary? _usageSummary(UsageYear usage) {
    // No rows in the year and no first day anywhere: the table is empty, so
    // there is no date to open an empty state with.
    final since = usage.since;
    if (!usage.recorded && since == null) return null;
    return UsageSummary(
      opens: usage.opens,
      activeDays: usage.activeDays,
      foregroundMinutes: (usage.foregroundSeconds / 60).round(),
      busiestHour: usage.busiestHour,
      hours: usage.hours,
      screens: [for (final screen in usage.screens) screen.route],
      recordingSince: since ?? DateTime.utc(usage.year),
      recorded: usage.recorded,
    );
  }

  /// The weather section, or null when the store has never recorded a day.
  WeatherYearSummary? _weatherSummary(WeatherYear weather) {
    final since = weather.since;
    if (weather.recordedDays == 0 && since == null) return null;
    return WeatherYearSummary(
      recordedDays: weather.recordedDays,
      recordingSince: since ?? DateTime.utc(weather.year),
      hottest: _dayValue(weather.hottest),
      coldest: _dayValue(weather.coldest),
      wettest: _dayValue(weather.wettest),
    );
  }

  WeatherDayValue? _dayValue(WeatherExtreme? extreme) {
    if (extreme == null) return null;
    final town = _towns.byCode(extreme.town);
    return WeatherDayValue(
      day: extreme.day,
      value: extreme.value,
      town: town == null ? null : '${town.cityName} ${town.townName}',
    );
  }

  /// The movement section, scanned on a background isolate because
  /// [LocationTrack.scan] is blocking.
  Future<_TrackScan?> _scan(int year) async {
    try {
      final track = await LocationTrack.open();
      if (track == null) return null;
      final path = track.path;
      // Closed before the scan: the scan opens its own read-only connection
      // (a connection cannot cross an isolate boundary), and holding this one
      // open would leak it for the life of the page.
      await track.close();

      // Taipei's year, not UTC's: a fix at 00:30 on 1 January belongs to the
      // new year, and Taipei is eight hours ahead of the stored instants.
      final from = _taipeiYearStartUtc(year);
      final to = _taipeiYearStartUtc(year + 1);
      final pathMonth = lastFinishedMonth(year, AppTime.utc8);
      // The closure is a **top-level** function's argument, not a capture of
      // this instance: `Isolate.run` sends the closure to the new isolate, and
      // a closure that reached back into this object would drag a
      // `SqliteDatabase` (and the whole repository) along with it.
      return await Isolate.run(() => _scanTrackYear(path, from, to, pathMonth));
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'scanning the track for $year');
      return null;
    }
  }

  /// The places section: the same scan's dwell per cell, resolved to townships.
  ///
  /// The boundaries asset is awaited here rather than in the isolate — the
  /// resolution is point-in-polygon against a table that is already loaded on
  /// this isolate, and shipping 350k vertices to a worker to save a few
  /// milliseconds would cost more than it saves.
  Future<PlacesSummary?> _places(_TrackScan? scan) async {
    if (scan == null || scan.dwell.isEmpty) return null;
    try {
      final boundaries = await _boundaries;
      return aggregatePlaces(
        dwellByCell: scan.dwell,
        nightByCell: scan.night,
        codeAt: boundaries.codeAt,
        townOf: (code) {
          final town = _towns.byCode(code);
          return town == null
              ? null
              : (
                  code: town.code,
                  cityName: town.cityName,
                  townName: town.townName,
                );
        },
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'resolving the year\'s townships');
      return null;
    }
  }

  /// The earthquake section: what the user's city felt, at intensity 1 or more.
  ///
  /// A failure here is logged and nothing else — the review is mostly about the
  /// user's own year, and losing its network section must not cost them the
  /// other cards.
  ///
  /// **Every intensity in [QuakeSummary] is the CITY's**, never the report's
  /// own: `PartialEarthquakeReport.intensity` is the nationwide maximum, which
  /// on a big event belongs to a town hundreds of kilometres away. The city's
  /// value comes from the server, which is the only place that knows the
  /// per-area breakdown: one request per level (`cityMinInt: k, cityMaxInt: k`)
  /// gives that level's list exactly, and their sizes are the distribution.
  /// One failed level fails the whole distribution — a chart missing a bar
  /// understates precisely the level that could not be read.
  Future<QuakeSummary?> _quakes(int year) async {
    try {
      final city = (await _city())?.trim();
      if (city == null || city.isEmpty) return null;

      final from = '$year-01-01';
      final to = '$year-12-31';

      final felt = await _listAll(from: from, to: to, city: city, min: 1);
      if (felt == null) {
        Log.warning('year review: earthquake list failed for $city $year');
        return null;
      }

      final monthly = List<int>.filled(12, 0);
      for (final report in felt) {
        monthly[_taipeiMonth(report.time) - 1]++;
      }

      if (felt.isEmpty) {
        return QuakeSummary(
          feltCount: 0,
          maxIntensity: null,
          city: city,
          monthly: monthly,
          distribution: const {},
        );
      }

      // The nationwide maximum bounds the city's, so there is no level above it
      // worth asking about.
      var upper = 0;
      for (final report in felt) {
        if (report.intensity > upper) upper = report.intensity;
      }
      final ceiling = upper.clamp(1, 9);

      // Asked side by side: the levels are independent, and one after another
      // they were up to nine round trips in a row before the page could open.
      final levels = [for (var level = 1; level <= ceiling; level++) level];
      final lists = await Future.wait([
        for (final level in levels)
          _listAll(from: from, to: to, city: city, min: level, max: level),
      ]);
      final byLevel = <int, List<PartialEarthquakeReport>>{};
      for (var i = 0; i < levels.length; i++) {
        final level = levels[i];
        final rows = lists[i];
        if (rows == null) {
          Log.warning(
            'year review: intensity $level list failed for $city $year',
          );
          return QuakeSummary(
            feltCount: felt.length,
            maxIntensity: null,
            city: city,
            monthly: monthly,
            distribution: null,
            // The count and the months are known; which one was how strong is
            // not, so the chip for it is left out rather than guessed.
            latest: _highlight(_newest(felt), null),
          );
        }
        byLevel[level] = rows;
      }

      final distribution = <int, int>{};
      var maxIntensity = 0;
      for (final entry in byLevel.entries) {
        if (entry.value.isEmpty) continue;
        distribution[entry.key] = entry.value.length;
        if (entry.key > maxIntensity) maxIntensity = entry.key;
      }

      final strongestReports = byLevel[maxIntensity] ?? const [];
      final latestReport = _newest(felt);
      final latestIntensity = _levelOf(latestReport.id, byLevel);

      return QuakeSummary(
        feltCount: felt.length,
        maxIntensity: distribution.isEmpty ? null : maxIntensity,
        city: city,
        monthly: monthly,
        distribution: distribution,
        strongest: strongestReports.isEmpty
            ? null
            : _highlight(_newest(strongestReports), maxIntensity),
        latest: _highlight(latestReport, latestIntensity),
      );
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading earthquake reports for $year');
      return null;
    }
  }

  /// Every report matching [min]/[max] this city felt, or null when any page
  /// failed or the last one allowed was still full — a partial list would be a
  /// wrong count, not a smaller one.
  Future<List<PartialEarthquakeReport>?> _listAll({
    required String from,
    required String to,
    String? city,
    int? min,
    int? max,
    double? minMagnitude,
  }) async {
    final reports = <PartialEarthquakeReport>[];
    for (var page = 1; page <= _maxPages; page++) {
      final result = await _reports.list(
        limit: _pageSize,
        page: page,
        query: ReportListQuery(
          startTime: from,
          endTime: to,
          city: city,
          cityMinInt: min,
          cityMaxInt: max,
          minMagnitude: minMagnitude,
        ),
      );
      final rows = result.valueOrNull;
      if (rows == null) return null;
      reports.addAll(rows);
      if (rows.length < _pageSize) return reports;
    }
    Log.warning('year review: more than $_maxPages pages of earthquakes');
    return null;
  }

  /// The nationwide section: magnitude-4.0-or-larger reports, anywhere.
  ///
  /// No city, no location, no local history — the catalogue is the only
  /// source, and a threshold high enough that a year's list fits in the
  /// pagination cap. A failed or truncated list is null, never a partial
  /// count, for the same reason the felt list is.
  Future<NationwideQuakeSummary?> _nationwideQuakes(int year) async {
    try {
      final from = '$year-01-01';
      final to = '$year-12-31';
      final countiesFuture = _countyIntensities(from, to);
      final reports = await _listAll(from: from, to: to, minMagnitude: 4.0);
      if (reports == null) {
        Log.warning('year review: nationwide earthquake list failed for $year');
        return null;
      }
      if (reports.isEmpty) {
        return NationwideQuakeSummary(
          count: 0,
          monthly: List<int>.filled(12, 0),
          points: const [],
        );
      }
      final monthly = List<int>.filled(12, 0);
      for (final report in reports) {
        monthly[_taipeiMonth(report.time) - 1]++;
      }
      final oldestFirst = [...reports]
        ..sort((a, b) {
          final byTime = a.time.compareTo(b.time);
          return byTime != 0 ? byTime : a.id.compareTo(b.id);
        });
      return NationwideQuakeSummary(
        count: reports.length,
        monthly: monthly,
        points: [
          for (final report in oldestFirst)
            NationwideQuakePoint(
              latitude: report.latitude,
              longitude: report.longitude,
              intensity: report.intensity,
            ),
        ],
        countyIntensities: await countiesFuture,
        strongest: _strongestNationwide(reports),
      );
    } catch (error, stackTrace) {
      Log.handle(
        error,
        stackTrace,
        'reading nationwide earthquake reports for $year',
      );
      return null;
    }
  }

  /// The strongest intensity each county felt, or null when any could not be
  /// read.
  ///
  /// A list row only has the nationwide maximum, so each county is asked
  /// whether it felt level k or more, halving the scale each time: three or
  /// four one-row requests, where the details of a year's reports would be
  /// hundreds.
  Future<Map<String, int>?> _countyIntensities(String from, String to) async {
    Future<int?> strongestIn(String county) async {
      var low = 0;
      var high = 9;
      while (low < high) {
        final level = (low + high + 1) ~/ 2;
        final result = await _reports.list(
          limit: 1,
          query: ReportListQuery(
            startTime: from,
            endTime: to,
            city: county,
            cityMinInt: level,
          ),
        );
        final rows = result.valueOrNull;
        if (rows == null) return null;
        if (rows.isEmpty) {
          high = level - 1;
        } else {
          low = level;
        }
      }
      return low;
    }

    try {
      final counties = _towns.cities;
      final levels = await Future.wait(counties.map(strongestIn));
      final felt = <String, int>{};
      for (var i = 0; i < counties.length; i++) {
        final level = levels[i];
        if (level == null) {
          Log.warning('year review: no intensity for ${counties[i]}');
          return null;
        }
        if (level > 0) felt[counties[i]] = level;
      }
      return felt;
    } catch (error, stackTrace) {
      Log.handle(error, stackTrace, 'reading the county intensities');
      return null;
    }
  }

  /// The largest report; a magnitude tie goes to the most recent one.
  static NationwideQuakeHighlight _strongestNationwide(
    List<PartialEarthquakeReport> reports,
  ) {
    var worst = reports.first;
    for (final report in reports) {
      if (report.magnitude > worst.magnitude ||
          (report.magnitude == worst.magnitude && report.time > worst.time)) {
        worst = report;
      }
    }
    return NationwideQuakeHighlight(
      id: worst.id,
      magnitude: worst.magnitude,
      intensity: worst.intensity,
      location: worst.shortLocation,
      time: worst.time,
    );
  }

  /// Which level's list [id] appears in, or null when it is in none (a report
  /// the level queries filtered out for a reason of the server's own).
  static int? _levelOf(
    String id,
    Map<int, List<PartialEarthquakeReport>> byLevel,
  ) {
    for (final entry in byLevel.entries) {
      for (final report in entry.value) {
        if (report.id == id) return entry.key;
      }
    }
    return null;
  }

  static PartialEarthquakeReport _newest(
    List<PartialEarthquakeReport> reports,
  ) {
    var newest = reports.first;
    for (final report in reports) {
      if (report.time > newest.time) newest = report;
    }
    return newest;
  }

  static QuakeHighlight _highlight(
    PartialEarthquakeReport report,
    int? cityIntensity,
  ) => QuakeHighlight(
    id: report.id,
    magnitude: report.magnitude,
    location: report.shortLocation,
    time: report.time,
    intensity: cityIntensity,
  );

  /// 00:00 Taipei on 1 January of [year], as the UTC instant the track stores.
  static DateTime _taipeiYearStartUtc(int year) =>
      DateTime.utc(year).subtract(const Duration(hours: 8));

  static int _taipeiMonth(int millis) => DateTime.fromMillisecondsSinceEpoch(
    millis,
    isUtc: true,
  ).add(const Duration(hours: 8)).month;
}

/// What one walk of the track file yields: the distance summary and the
/// per-cell dwell the places card needs, from the same pass.
typedef _TrackScan = ({
  TrackSummary? track,
  Map<int, int> dwell,
  Map<int, int> night,
});

/// Walks one year of the track and folds it into both summaries.
///
/// Top level, and taking nothing but its arguments, because it runs inside
/// [Isolate.run]: a closure over the calling instance would be sent — with the
/// database handle hanging off it — instead of four plain values. The result
/// is a record of a summary object and two `int` maps, all of which survive the
/// hand-off.
_TrackScan _scanTrackYear(
  String path,
  DateTime from,
  DateTime to,
  int? pathMonth,
) {
  final accumulator = TrackStatsAccumulator(pathMonth: pathMonth);
  LocationTrack.scan(path, from, accumulator.add, to: to);
  return (
    track: accumulator.build(),
    dwell: accumulator.dwellByCell,
    night: accumulator.nightByCell,
  );
}
