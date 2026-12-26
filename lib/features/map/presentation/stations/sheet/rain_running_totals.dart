/// How much rain a station's trend adds up to, reading by reading.
library;

import 'package:fl_chart/fl_chart.dart';

/// The running rain total (mm) at each bar of a station's rain trend, with
/// every stretch of rain counted once.
///
/// Each sample is the rain of the 60 minutes before its time. The 24-hour
/// range has one every 10 minutes — about 143, the odd one missing — so every
/// 10 minutes of rain is in six bars, and adding every bar counted each shower
/// about six times: at C1SA50 on 2026-11-28 the bars added up to 53 mm against
/// CWA's own 24-hour total of 9.5 mm. The 7-day range has one sample an hour,
/// on the hour.
///
/// So only samples at least an hour apart are added, walking back from the
/// newest: it is counted, then the latest sample at or before an hour before
/// the last one counted, until the samples run out. The counted hours never
/// overlap, and the newest ends where the series does. Adding the last sample
/// of each clock hour instead went wrong at both ends whenever the newest
/// sample was not at :50: it overlapped the previous clock hour's :50 sample
/// by up to 50 minutes, and the oldest clock hour, cut short by the series'
/// start, still added its :50 sample, which could hold rain from before the
/// 24 hours.
///
/// With no sample missing, a series reaching back between 23 and 24 hours —
/// as the 24-hour range's does — gives exactly the 24 hours up to the newest
/// sample, CWA's own 24-hour figure; on 2026-11-28 it matched CWA at 20 of the
/// 25 wettest stations, and the other five were missing samples. When the
/// sample an hour back is missing, the latest one before it stands in: the
/// minutes between go uncounted, and every older hour shifts that much
/// earlier, so the oldest can reach as far back past the 24 hours. Nothing is
/// ever counted twice. The 7-day range's samples are already an hour apart,
/// so every one is added, as before. Only differences between times are used,
/// so the time zone plays no part.
///
/// A counted bar's total includes itself; any other bar carries the total of
/// the last counted bar at or before it, or 0 before the first. The newest bar
/// is always counted, so the last total — the legend — is the whole series'.
/// [spots] are in time order, `x` in Unix seconds.
List<double> rainRunningTotals(List<FlSpot> spots) {
  const hourSec = 3600;
  final counted = List.filled(spots.length, false);
  for (var i = spots.length - 1; i >= 0;) {
    counted[i] = true;
    final edge = spots[i].x - hourSec;
    do {
      i--;
    } while (i >= 0 && spots[i].x > edge);
  }
  final totals = <double>[];
  var total = 0.0;
  for (var i = 0; i < spots.length; i++) {
    if (counted[i]) total += spots[i].y;
    totals.add(total);
  }
  return totals;
}
