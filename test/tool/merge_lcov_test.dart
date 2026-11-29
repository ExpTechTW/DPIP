/// `tool/internal/merge_lcov.sh`, which turns the CI shards' reports into the
/// one Codecov is sent.
///
/// A merge is only worth having if it says what a single run would have said,
/// so each test here is one way it could quietly say something else: a hit
/// lost, a file dropped, or a kind of record thrown away.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Writes [reports] to a scratch directory, merges them with the real script,
/// and returns its result with the merged text — empty when nothing was
/// written.
(ProcessResult, String) merge(List<String> reports) {
  final dir = Directory.systemTemp.createTempSync('dpipmergelcov');
  addTearDown(() => dir.deleteSync(recursive: true));
  final paths = [
    for (var i = 0; i < reports.length; i++)
      (File('${dir.path}/part$i.info')..writeAsStringSync(reports[i])).path,
  ];
  final out = File('${dir.path}/lcov.info');
  final result = Process.runSync('bash', [
    '${Directory.current.path}/tool/internal/merge_lcov.sh',
    out.path,
    ...paths,
  ]);
  return (result, out.existsSync() ? out.readAsStringSync() : '');
}

void main() {
  test('hits are summed per line, and LF and LH counted again', () {
    final (result, merged) = merge([
      'SF:lib/a.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record\n',
      'SF:lib/a.dart\nDA:2,3\nDA:3,0\nLF:2\nLH:1\nend_of_record\n',
    ]);

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(
      merged,
      'SF:lib/a.dart\nDA:1,1\nDA:2,3\nDA:3,0\nLF:3\nLH:2\nend_of_record\n',
    );
  });

  test('a file only one report has is kept, missed lines and all', () {
    final (result, merged) = merge([
      'SF:lib/a.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n',
      'SF:lib/b.dart\nDA:7,0\nLF:1\nLH:0\nend_of_record\n',
    ]);

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(merged, contains('SF:lib/a.dart\nDA:1,1\nLF:1\nLH:1\n'));
    expect(merged, contains('SF:lib/b.dart\nDA:7,0\nLF:1\nLH:0\n'));
  });

  test('a record it does not understand stops it, and nothing is written', () {
    final (result, merged) = merge([
      'SF:lib/a.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n',
      'SF:lib/a.dart\nDA:1,1\nBRDA:1,0,0,1\nLF:1\nLH:1\nend_of_record\n',
    ]);

    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('BRDA'));
    expect(merged, isEmpty, reason: 'half a report reads as a coverage drop');
  });
}
