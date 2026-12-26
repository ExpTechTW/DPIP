#!/usr/bin/env bash
# Everything .github/workflows/ci.yml runs, in one command.
#
#     tool/check.sh                 # cached where it is safe to cache
#     DPIP_NO_CACHE=1 tool/check.sh # run everything, trusting nothing
#
# A green run here means a green CI. The list below is the authority for that
# claim — when a step is added to ci.yml it has to be added here too, or this
# starts lying and the next person finds out from a red PR on a branch that was
# green.
#
# Ordered by how fast it fails. Format and the analyzer come first because they
# fail on files you did not touch; the shell gates are cheap and need no
# toolchain; the tests are last because they are the only part measured in
# minutes.
#
# Four steps are content-hash cached (see `cached` in dev/_lib.sh): the
# analyzer, codegen, the report-picture fixtures and the test suite. Together
# they are almost all of the wall-clock, and all four depend only on files — so
# a second run over an unchanged tree is free, and a one-byte edit anywhere in
# their inputs re-runs them. The cheap gates are never cached: they finish in
# about a second each, and a stale answer from a cache is worth less than that.
#
# Not run here, and on purpose:
#   - `pub get`. CI installs dependencies; a developer already has them, and
#     `check/pubspec_lock.sh` is what catches a lockfile that disagrees.
#   - `check/commits.sh`. It belongs to `tool/commit.sh`, which is where you
#     are when a commit message is the thing being decided.
#   - `tool/dev/test_android.sh`. The Kotlin Widget tests need the Android SDK
#     and Gradle, which this macOS-and-Linux gate does not require; android.yml
#     runs them. The list above is still what ci.yml runs, which is what this
#     script claims to be.
source "$(dirname "${BASH_SOURCE[0]}")/dev/_lib.sh"
cd "$(repo_root)"

step 'format + analyze'
cached analyze "$(cache_key "${CODE_INPUTS[@]}")" tool/dev/analyze.sh

# Most of these finish in under a quarter of a second and are run every time:
# hashing their inputs would cost as much as running them, and a cache that
# saves nothing is a cache that can only be wrong. The two workflow gates
# download their linter on the first run in a clone, and take a few hundredths
# of a second on every run after that.
for gate in workflows workflow_security tooling l10n pubspec_lock \
  notification_sounds build_info widget_township_resources; do
  step "check/$gate"
  "tool/check/$gate.sh"
done

# These walk every .dart file in lib/ and take 5.9 s, 2.2 s and 0.5 s, which
# is most of what is left once the toolchain steps are cached. They read lib/,
# wall_clock packages/ as well, and nothing else, so the key is narrow and
# invalidates exactly when it should.
for gate in layering storage wall_clock; do
  step "check/$gate"
  cached "$gate" "$(cache_key lib packages "tool/check/$gate.sh")" "tool/check/$gate.sh"
done

step 'codegen is up to date'
# A stale *.freezed.dart / *.g.dart compiles and ships, so CI regenerates and
# fails if anything moved. CI can do that with `git diff --exit-code` because
# its checkout is clean; here it cannot — a developer running this has
# uncommitted work by definition, and diffing against HEAD would report their
# own edits as stale codegen.
#
# So compare the generated files against *themselves*, before and after. That
# asks the real question — does a fresh run produce what is already on disk —
# and it is indifferent to everything else in the tree.
#
# build_info.g.dart is excluded because it can never match: it holds the hash
# of the commit it is committed in.
generated_hashes() {
  require_sha256 || return
  git ls-files -co --exclude-standard -- '*.g.dart' '*.freezed.dart' |
    grep -v '^lib/core/build_info\.g\.dart$' |
    LC_ALL=C sort | tr '\n' '\0' | xargs -0 "${SHA256[@]}"
}

codegen_check() {
  local before after
  before="$(generated_hashes)"
  tool/dev/codegen.sh
  after="$(generated_hashes)"
  [[ $before == "$after" ]] && return 0

  printf 'Generated files changed — the committed codegen is stale:\n' >&2
  diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") |
    sed -n 's/^[<>] *[0-9a-f]*  */  /p' | LC_ALL=C sort -u >&2
  return 1
}
cached codegen "$(cache_key "${CODE_INPUTS[@]}")" codegen_check

step 'report-picture C ABI (host fixtures)'
# A plain `flutter test` skips this group: it needs a C test double compiled by
# `cc`, and only tool/dev/test_report_picture.sh passes the define. Left out of
# this list it would never gate a PR, and `coverage.sh` would report it as
# skipped rather than failed.
case "$(uname -s)" in
  Darwin|Linux)
    cached report_picture "$(
      cache_key test/shared/seismic \
        test/core/platform/native_library_test.dart \
        lib/shared/seismic/report_picture tool/dev/test_report_picture.sh \
        pubspec.yaml pubspec.lock
    )" tool/dev/test_report_picture.sh
    ;;
  *) printf '  skipped — the host C fixtures need macOS or Linux\n' >&2 ;;
esac

step 'test (with coverage)'
# The suite as CI runs it. CI's test jobs are tool/dev/coverage.sh, each with a
# `--shard` whose files together are exactly this run's, and running a
# different command here is how this list and ci.yml would start to disagree:
# the coverage run also compiles one test that imports every library in lib/,
# and a file that does not build on the test VM fails there and nowhere in
# tool/dev/test.sh. It caches itself on the same inputs the suite reads, and a
# run leaves the report in coverage/ current as a side effect.
tool/dev/coverage.sh --if-changed

step 'all gates passed'
