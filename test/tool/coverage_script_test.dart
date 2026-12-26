/// `tool/dev/coverage.sh`, end to end, against a fake toolchain.
///
/// The script is thin, but each thing it decides is a way to report a coverage
/// run that did not happen: a failed suite recorded as a pass, or a refresh
/// that never happens after an edit. These run the real script and `_lib.sh` in
/// a throwaway repository, with `mise` stubbed so `flutter test` is a fixture
/// instead of a minute.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Writes the lcov a real run would have written, logs each call with its
/// arguments, one line a call, and exits with `FAKE_EXIT`.
///
/// The lcov is written *before* a failing exit, and that order is the point:
/// `flutter test` collects coverage and only then exits with the suite's status
/// (flutter_tools `TestCommand`), so a failed run still leaves a
/// complete-looking file behind. A fake that wrote nothing on failure would let
/// a script that stamped that run as a pass go unnoticed.
const _fakeMise = r'''#!/bin/sh
echo "run $*" >> "$FAKE_LOG"
path=coverage/lcov.info
while [ $# -gt 0 ]; do
  if [ "$1" = --coverage-path ]; then path="$2"; fi
  shift
done
mkdir -p "$(dirname "$path")"
cat > "$path" <<LCOV
SF:lib/a.dart
DA:1,1
DA:2,${FAKE_EXIT:-0}
LF:2
LH:1
end_of_record
LCOV
exit "${FAKE_EXIT:-0}"
''';

class Repo {
  Repo._(this.dir);

  final Directory dir;

  static Repo create() {
    final dir = Directory.systemTemp.createTempSync('dpipcovscript');
    addTearDown(() => dir.deleteSync(recursive: true));
    Process.runSync('git', ['init', '-q', dir.path]);
    for (final path in ['tool/dev/_lib.sh', 'tool/dev/coverage.sh']) {
      final target = File('${dir.path}/$path')
        ..parent.createSync(recursive: true);
      File('${Directory.current.path}/$path').copySync(target.path);
    }
    Process.runSync('chmod', ['+x', '${dir.path}/tool/dev/coverage.sh']);
    File('${dir.path}/lib/a.dart')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('int a() => 1;\n');
    File('${dir.path}/lib/a_part.dart')
        .writeAsStringSync("part of 'a.dart';\n");
    File('${dir.path}/test/a_test.dart')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('void main() {}\n');
    // What a checkout ignores; the report must not invalidate the cache key it
    // is computed alongside.
    File('${dir.path}/.gitignore')
        .writeAsStringSync('/coverage/\n/.dart_tool/\n');

    final bin = Directory('${dir.path}/bin')..createSync();
    final mise = File('${bin.path}/mise')..writeAsStringSync(_fakeMise);
    Process.runSync('chmod', ['+x', mise.path]);
    return Repo._(dir);
  }

  File get lcov => File('${dir.path}/coverage/lcov.info');
  File get _log => File('${dir.path}/fake.log');
  int get flutterRuns => _log.existsSync() ? _log.readAsLinesSync().length : 0;

  /// What the last run handed `flutter test --coverage`.
  List<String> get lastTargets {
    final words = _log.readAsLinesSync().last.split(' ');
    return words.sublist(words.indexOf('--coverage-package') + 2);
  }

  /// The pattern of package names the last run counted.
  RegExp get lastPackages {
    final words = _log.readAsLinesSync().last.split(' ');
    return RegExp(words[words.indexOf('--coverage-package') + 1]);
  }

  /// Adds empty test files, and anything else, at [paths].
  void add(Iterable<String> paths) {
    for (final path in paths) {
      File('${dir.path}/$path')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('void main() {}\n');
    }
  }

  ProcessResult run({
    bool ifChanged = false,
    int exit = 0,
    List<String> args = const [],
  }) => Process.runSync(
    '${dir.path}/tool/dev/coverage.sh',
    [if (ifChanged) '--if-changed', ...args],
    workingDirectory: dir.path,
    environment: {
      'PATH': '${dir.path}/bin:${Platform.environment['PATH']}',
      // Past require_mise: the fake is not an SDK install to inspect.
      'DPIP_MISE_CHECKED': '1',
      'DPIP_NO_CACHE': '',
      'FAKE_LOG': _log.path,
      'FAKE_EXIT': '$exit',
    },
  );
}

void main() {
  test('a run writes the report and imports every library', () {
    final repo = Repo.create();

    final result = repo.run();

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(repo.lcov.readAsStringSync(), contains('SF:lib/a.dart'));
    final all = File(
      '${repo.dir.path}/.dart_tool/dpip_coverage/all_libraries_test.dart',
    ).readAsStringSync();
    expect(all, contains("import 'package:dpip/a.dart' as l0;"));
    expect(
      all,
      isNot(contains('a_part.dart')),
      reason: '`part of` cannot be imported',
    );
  });

  test('the packages in packages/ are counted with the app', () {
    final repo = Repo.create()
      ..add([
        'packages/sky/pubspec.yaml',
        'packages/sky/lib/sky.dart',
        'packages/sky/lib/src/haze.dart',
      ]);

    final result = repo.run();

    expect(result.exitCode, 0, reason: '${result.stderr}');
    final all = File(
      '${repo.dir.path}/.dart_tool/dpip_coverage/all_libraries_test.dart',
    ).readAsStringSync();
    expect(all, contains("import 'package:sky/sky.dart' as l"));
    expect(all, contains("import 'package:sky/src/haze.dart' as l"));
    expect(repo.lastPackages.hasMatch('dpip'), isTrue);
    expect(repo.lastPackages.hasMatch('sky'), isTrue);
    expect(repo.lastPackages.hasMatch('skyline'), isFalse);
  });

  test('--if-changed skips an unchanged tree and reruns after an edit', () {
    final repo = Repo.create();
    expect(repo.run().exitCode, 0);
    expect(repo.flutterRuns, 1);

    expect(repo.run(ifChanged: true).exitCode, 0);
    expect(repo.flutterRuns, 1, reason: 'nothing the suite reads has changed');

    File('${repo.dir.path}/lib/a.dart').writeAsStringSync('int a() => 2;\n');
    expect(repo.run(ifChanged: true).exitCode, 0);
    expect(repo.flutterRuns, 2, reason: 'an edit is exactly when to refresh');
  });

  test('--if-changed still runs when there is no report to keep', () {
    final repo = Repo.create();
    expect(repo.run().exitCode, 0);
    repo.lcov.deleteSync();

    expect(repo.run(ifChanged: true).exitCode, 0);

    expect(repo.flutterRuns, 2);
    expect(repo.lcov.existsSync(), isTrue);
  });

  test('a failing suite fails, and its tree is not stamped as passing', () {
    final repo = Repo.create();
    expect(repo.run().exitCode, 0);
    File('${repo.dir.path}/lib/a.dart').writeAsStringSync('int a() => 3;\n');

    final failed = repo.run(exit: 1);

    expect(failed.exitCode, isNot(0));
    // The same tree again: had the failure been stamped as a pass, this would
    // be skipped.
    expect(repo.run(ifChanged: true).exitCode, 0);
    expect(repo.flutterRuns, 3);
  });

  group('--shard', () {
    // Five test files, one of them below a subdirectory, beside a file that is
    // not a test: the deal has to follow flutter_tools' rule for what a test
    // file is, not merely list test/.
    const tests = [
      'test/a_test.dart',
      'test/b_test.dart',
      'test/sub/c_test.dart',
      'test/sub/d_test.dart',
      'test/z_test.dart',
    ];
    const allLibraries = '.dart_tool/dpip_coverage/all_libraries_test.dart';

    Repo withTests() =>
        Repo.create()..add([...tests.skip(1), 'test/sub/helpers.dart']);

    test('the shards between them run every test file once', () {
      final repo = withTests();
      final shards = <List<String>>[];
      for (var k = 1; k <= 3; k++) {
        final result = repo.run(args: ['--shard', '$k/3']);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        shards.add(repo.lastTargets);
      }

      final files = [for (final s in shards) ...s]..remove(allLibraries);
      expect(files..sort(), tests);
      expect(shards.first, contains(allLibraries));
      expect(
        [for (final s in shards.skip(1)) ...s],
        isNot(contains(allLibraries)),
        reason: 'one shard is enough to put every library on the books',
      );
    });

    test('a shard leaves no stamp: the full suite still runs after it', () {
      final repo = withTests();
      expect(repo.run(args: ['--shard', '1/1']).exitCode, 0);
      expect(repo.lcov.existsSync(), isTrue);

      expect(repo.run(ifChanged: true).exitCode, 0);

      expect(
        repo.flutterRuns,
        2,
        reason: 'a share of the suite passing says nothing about the rest',
      );
      expect(repo.lastTargets, ['test', allLibraries]);
    });

    test('a failing shard fails', () {
      final repo = withTests();

      expect(repo.run(args: ['--shard', '2/3'], exit: 1).exitCode, isNot(0));
    });

    test('a shard with no files refuses instead of running all of test/', () {
      final repo = withTests();

      expect(repo.run(args: ['--shard', '6/6']).exitCode, 2);
      expect(repo.flutterRuns, 0);
    });

    test('a malformed shard is refused', () {
      final repo = withTests();
      for (final shard in ['0/2', '3/2', '2', '1/0', 'a/b', '']) {
        expect(repo.run(args: ['--shard', shard]).exitCode, 2, reason: shard);
      }
      expect(repo.run(args: ['--shard']).exitCode, 2);
      expect(repo.flutterRuns, 0);
    });
  });
}
