import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Loads the bundled seismic P/S travel-time table into the domain
/// [SeismicTravelTimeTable].
///
/// The asset (`assets/travel_time.json.Z`, gzip → JSON) is the CWA travel-time
/// model keyed by focal depth: `{ "<depthKm>": [ {"P":…,"S":…,"R":…}, … ] }`,
/// where each row is the P/S travel time (s) at epicentral radius `R` (km).
/// It ends at R = 2000 km; the loader appends the TauP IASP91 tail
/// (`assets/travel_time_iasp91_tail.json.Z`, radii 2250–20000km) so arrival
/// queries reach
/// 20000 km. The merged table is all the domain ever sees, so the domain
/// stays Flutter-free and the iOS S-wave codec covers the tail too.
/// Why the tail exists: past the last bundled row, the domain's lookup
/// returns 0, which callers treat as an S-wave time of zero - arrival time
/// equals the origin time, so a distant quake (e.g. a NIED report from
/// off Nemuro, ~3000 km away) shows as already arrived instead of
/// counting down. The tail gives those distances a real travel time.

class SeismicTravelTimeSource {
  const SeismicTravelTimeSource();

  Future<SeismicTravelTimeTable> load() async {
    final bytes = await rootBundle.load('assets/travel_time.json.Z');
    final tailBytes = await rootBundle.load(
      'assets/travel_time_iasp91_tail.json.Z',
    );
    // gzip, JSON decode *and* the row build all off the UI isolate: this is a
    // 213 KB asset (833 KB inflated, 25,016 rows) and it loads at bootstrap,
    // so the assembly would land in the first-frame window. The IASP91 tail
    // rows are appended to the same depth lists, past the last bundled row.
    final rowsByDepth = await Isolate.run(() {
      final json = jsonDecode(
        utf8.decode(gzip.decode(bytes.buffer.asUint8List())),
      ) as Map<String, dynamic>;
      final rowsByDepth = <int, List<TravelTimeRow>>{
        for (final entry in json.entries)
          int.parse(entry.key): [
            for (final row in entry.value as List)
              (
                p: ((row as Map)['P'] as num).toDouble(),
                r: (row['R'] as num).toDouble(),
                s: (row['S'] as num).toDouble(),
              ),
          ],
      };
      final tail = jsonDecode(
        utf8.decode(gzip.decode(tailBytes.buffer.asUint8List())),
      ) as Map<String, dynamic>;
      // A depth missing from either side, or a tail that does not continue
      // the base grid, must fail the load: silently skipping one would leave
      // depths on different radius grids, the S-wave codec would refuse the
      // table, and every Live Activity arrival would read 未提供.
      List<double>? tailRadii;
      for (final entry in tail.entries) {
        final rows = rowsByDepth[int.parse(entry.key)];
        if (rows == null) {
          throw FormatException(
            'IASP91 tail depth ${entry.key} is not in the travel-time table',
          );
        }
        final radii = <double>[
          for (final row in entry.value as List)
            ((row as List)[0] as num).toDouble(),
        ];
        for (var i = 0; i < radii.length; i++) {
          if (i > 0 && radii[i] <= radii[i - 1]) {
            throw const FormatException('IASP91 tail radii are not ascending');
          }
          if (i == 0 && radii[i] <= rows.last.r) {
            throw FormatException(
              'IASP91 tail starts at ${radii[i]} km, '
              'not past the last bundled row ${rows.last.r} km',
            );
          }
        }
        if (tailRadii == null) {
          tailRadii = radii;
        } else if (!_sameRadii(tailRadii, radii)) {
          throw FormatException(
            'IASP91 tail depth ${entry.key} has its own radius grid',
          );
        }
        for (final row in entry.value as List) {
          final knot = row as List;
          rows.add((
            p: (knot[1] as num).toDouble(),
            r: (knot[0] as num).toDouble(),
            s: (knot[2] as num).toDouble(),
          ));
        }
      }
      for (final depth in rowsByDepth.keys) {
        if (!tail.containsKey('$depth')) {
          throw FormatException(
            'travel-time table depth $depth has no IASP91 tail',
          );
        }
      }
      return rowsByDepth;
    });
    return SeismicTravelTimeTable(rowsByDepth);
  }
}

bool _sameRadii(List<double> a, List<double> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
