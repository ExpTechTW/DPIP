/// `tool/run.sh` — `flutter run` with the log coloured, on the pinned SDK.
///
/// A wrapper around a pipeline has one classic defect: the pipeline reports the
/// *last* command's status, so a failed build exits 0 and the wrapper hides the
/// thing it wraps. That is what these check.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Runs the wrapper's pipeline with a stub in place of `flutter`.
ProcessResult runWith({required int exitCode, String stdout = ''}) {
  final bin = Directory.systemTemp.createTempSync('fakeflutter');
  final stub = File('${bin.path}/flutter')
    ..writeAsStringSync(
      '#!/bin/sh\nprintf "%s" ${_q(stdout)}\nexit $exitCode\n',
    );
  Process.runSync('chmod', ['+x', stub.path]);
  addTearDown(() => bin.deleteSync(recursive: true));
  final root = Directory.current.path;
  return Process.runSync('bash', [
    '-c',
    'set -euo pipefail\n'
        '${bin.path}/flutter run | $root/tool/internal/colorize_logs.sh',
  ]);
}

String _q(String s) => "'${s.replaceAll("'", r"'\''")}'";
String _oid(String digit) => List.filled(40, digit).join();

ProcessResult runPrePush(String input) {
  final root = Directory.systemTemp.createTempSync('prepush');
  addTearDown(() => root.deleteSync(recursive: true));

  Process.runSync('git', ['init', '-q'], workingDirectory: root.path);
  final tool = Directory('${root.path}/tool')..createSync();
  final commit = File('${tool.path}/commit.sh')
    ..writeAsStringSync('#!/usr/bin/env bash\nprintf "%s\\n" "\$@"\n');
  Process.runSync('chmod', ['+x', commit.path]);

  final stdin = File('${root.path}/refs')..writeAsStringSync(input);
  final hook = '${Directory.current.path}/.githooks/pre-push';
  return Process.runSync('bash', [
    '-c',
    '${_q(hook)} origin unused < ${_q(stdin.path)}',
  ], workingDirectory: root.path);
}

void main() {
  test('Stories launcher scopes the local Xcode override to Release', () {
    for (final (args, override) in [
      (['ios'], true),
      (['ios', '--release', '--config-only'], true),
      (['ios', '--debug'], false),
      (['ios', '--profile'], false),
      (['run'], false),
      (['run', '--release'], true),
      (['android', '--release'], false),
      (['android-debug'], false),
      (['android-profile'], false),
      (['bundle'], false),
    ]) {
      // Inspect the launcher's final exec without running a build or device.
      final result = Process.runSync('bash', [
        '-c',
        r'''
unset XCODE_XCCONFIG_FILE
function exec() {
  echo "${XCODE_XCCONFIG_FILE:-none}"
  echo "$@"
}
source tool/dev/instagram_stories_internal.sh
''',
        'launcher',
        ...args,
      ]);
      final command = args.first == 'run'
          ? 'tool/run.sh'
          : 'tool/dev/build.sh ${args.first}';
      expect(result.exitCode, 0, reason: result.stderr.toString());
      expect((result.stdout as String).trim().split('\n'), [
        override
            ? '${Directory.current.resolveSymbolicLinksSync()}/ios/Flutter/InstagramStoriesInternal.xcconfig'
            : 'none',
        [command, '--flavor production', ...args.skip(1)].join(' '),
      ], reason: args.toString());
    }
  });

  test('a failed build is not reported as success', () {
    // Without `pipefail` this is 0, because the colouriser succeeded.
    expect(runWith(exitCode: 7).exitCode, 7);
  });

  test('a successful run stays successful', () {
    expect(runWith(exitCode: 0).exitCode, 0);
  });

  test('the output still passes through', () {
    final result = runWith(
      exitCode: 0,
      stdout: 'flutter: [INFO] | 1:00:00 1ms | started\n',
    );
    expect(result.stdout, contains('started'));
    expect(result.stdout, isNot(contains('flutter: ')));
  });

  test('the wrapper marks the launch as its own', () {
    // bootstrap warns when this is absent, because a launch that skips the
    // script gets a different SDK and an uncoloured log, and says so nowhere.
    // The exact value is pinned in launch_marker_test.dart — `=1` passed this
    // assertion while being read as `false`, so the value is checked where the
    // reader's rule is documented, not here.
    expect(_script(), contains('DPIP_RUN_SH'));
  });

  test('the wrapper runs flutter through the pinned toolchain', () {
    // A shell's PATH is resolved once and goes stale; `mise exec` re-reads
    // mise.toml every time. See AGENTS.md → Toolchain.
    expect(_script(), contains('pinned flutter run'));
    expect(_script(), isNot(contains('\nflutter run')));
  });

  test('the toolchain is named in exactly one place', () {
    // The rule the whole tool/ layout exists to make true: `mise exec` appears
    // in the one helper every script sources, and nowhere else. A second copy
    // is a second thing to forget when the toolchain moves — and forgetting is
    // silent, because the wrong SDK builds fine.
    final offenders =
        Directory('${Directory.current.path}/tool')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.sh'))
            .where((f) => f.readAsStringSync().contains('mise exec'))
            .map((f) => f.path.split('/tool/').last)
            .toList()
          ..sort();

    // tooling.sh has to spell the string out to search for it.
    expect(offenders, ['check/tooling.sh', 'dev/_lib.sh']);
  });

  test('the launcher refuses to start without mise', () {
    // The rule that has no second chance: a bare `flutter` builds, runs and
    // passes, off an SDK nobody chose. The launcher is where everybody passes
    // through, so it is where the refusal has to live.
    expect(_script(), contains('require_mise'));
  });

  test('the launcher checks the scripts before it starts anything', () {
    expect(_script(), contains('tool/check/tooling.sh'));
  });

  test('the launcher installs the repository git hooks for a fresh clone', () {
    final script = _script();

    expect(script, contains('git config --get core.hooksPath'));
    expect(script, contains('tool/dev/setup.sh'));
  });

  test('the Windows launcher refuses too', () {
    final ps1 = File('${Directory.current.path}/tool/run.ps1')
        .readAsStringSync();
    expect(ps1, contains('Get-Command mise'));
  });

  test('the commit briefing is enforced, not merely printed', () {
    // It printed "behind origin/main" and was read and ignored in the same
    // minute. A check nothing enforces is a check, then a habit, then neither.
    final preCommit = File('${Directory.current.path}/.githooks/pre-commit')
        .readAsStringSync();
    final prePush = File('${Directory.current.path}/.githooks/pre-push')
        .readAsStringSync();

    expect(preCommit, contains('tool/commit.sh'));
    expect(prePush, contains('tool/commit.sh'));

    // The two ask different questions. Commit time skips the gates, because a
    // minute per commit teaches everybody --no-verify; push time runs them,
    // because that is the last moment a mistake is still free.
    expect(preCommit, contains('--no-check'));
    expect(prePush, contains('--push'));
  });

  test('a no-op push does not run the commit gates', () {
    final oid = _oid('1');
    final result = runPrePush('refs/heads/main $oid refs/heads/main $oid\n');

    expect(result.exitCode, 0);
    expect(result.stdout, isEmpty);
    expect(result.stderr, isEmpty);
  });

  test('a tag push runs the gates after its refs are checked', () {
    final result = runPrePush(
      'refs/tags/v26.1 ${_oid('1')} refs/tags/v26.1 ${_oid('0')}\n',
    );

    expect(result.exitCode, 0);
    expect(result.stdout, '--push\n--push-refs-checked\n');
    expect(result.stderr, isEmpty);
  });

  test('a direct protected-branch push is rejected before the gates', () {
    for (final branch in ['main', 'master']) {
      final result = runPrePush(
        'refs/heads/$branch ${_oid('1')} '
        'refs/heads/$branch ${_oid('2')}\n',
      );

      expect(result.exitCode, 1, reason: branch);
      expect(result.stdout, isEmpty, reason: branch);
      expect(result.stderr, contains('refs/heads/$branch'), reason: branch);
    }
  });

  test('pre-commit stands aside mid-rebase and mid-merge', () {
    // `git commit` runs the hook during a conflicted rebase, with HEAD detached
    // and the branch state meaningless. Every answer it could give there is
    // about a tree that exists for the next few seconds.
    final hook = File('${Directory.current.path}/.githooks/pre-commit')
        .readAsStringSync();

    for (final state in [
      'rebase-merge',
      'rebase-apply',
      'MERGE_HEAD',
      'CHERRY_PICK_HEAD',
    ]) {
      expect(hook, contains(state), reason: '$state is not exempted');
    }
  });

  test('the toolchain probe does not depend on a shell builtin', () {
    // `mise exec` runs a binary, not a shell line. macOS ships
    // /usr/bin/command as a real executable and Linux does not, so
    // `mise exec -- command -v flutter` answered correctly on a laptop and
    // answered nothing on every Linux runner — which the guard then reported as
    // "the SDK is not installed". A probe that is wrong about the toolchain is
    // worse than no probe.
    // Code only. The comment above the fix has to be able to name the mistake
    // it describes, the same way tool/check/tooling.sh lets prose spell out the
    // command it bans.
    final code = File('${Directory.current.path}/tool/dev/_lib.sh')
        .readAsLinesSync()
        .where((l) => !l.trimLeft().startsWith('#'))
        .join('\n');

    expect(code, contains('mise which flutter'));
    for (final builtin in ['command -v', 'type -p', 'hash ']) {
      expect(
        code,
        isNot(contains('mise exec -- $builtin')),
        reason: '$builtin is a shell builtin; mise execs directly',
      );
    }
  });

  test('the git hooks point at a script that exists', () {
    // The hooks have no file extension, so a rename sweep over `*.sh` misses
    // them — and the failure is one line of shell noise on every commit that
    // nobody reads, while build_info.g.dart quietly stops being refreshed and
    // the Debug-info page names the wrong build.
    final hooks = Directory('${Directory.current.path}/.githooks').listSync();
    expect(hooks, isNotEmpty);

    for (final hook in hooks.whereType<File>()) {
      final target = RegExp(r'show-toplevel\)"?/(\S+?)"')
          .firstMatch(hook.readAsStringSync())
          ?.group(1);
      if (target == null) continue;
      expect(
        File('${Directory.current.path}/$target').existsSync(),
        isTrue,
        reason: '${hook.path.split('/').last} runs $target, which is not there',
      );
    }
  });

  test('every dev script goes through that helper', () {
    final scripts = Directory('${Directory.current.path}/tool/dev')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.sh') && !f.path.endsWith('_lib.sh'));

    for (final script in scripts) {
      expect(
        script.readAsStringSync(),
        contains('_lib.sh'),
        reason: '${script.path.split('/').last} does not source the helper',
      );
    }
  });
}

String _script() =>
    File('${Directory.current.path}/tool/run.sh').readAsStringSync();
