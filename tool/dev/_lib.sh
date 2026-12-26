# Shared by every script in tool/. Not runnable on its own.
#
# The one thing every script here has in common: it runs the toolchain through
# `mise exec --`, and nobody typing a command has to remember to. A shell's PATH
# is resolved once and `mise activate` caches it, so a toolchain bump leaves the
# old SDK on PATH until the session is replaced — and a build against the wrong
# SDK announces nothing. See AGENTS.md → Toolchain.
set -euo pipefail

# The repo root, whatever directory the script was invoked from.
repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd; }

# Git Bash, MSYS2 or Cygwin on Windows.
is_windows() {
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*) return 0 ;;
    *) return 1 ;;
  esac
}

# Refuses to go on without mise, and without mise owning the toolchain.
#
# A bare `flutter` is not merely discouraged here, it is forbidden — because the
# damage it does is invisible. It builds, it runs, the tests pass, and the only
# difference is that the SDK is not the one CI uses. That difference surfaces
# days later as a failure nobody can reproduce.
#
# Three separate things are checked, because there are three ways to end up with
# the wrong SDK and only the first one announces itself:
#
#   1. mise is not installed at all.
#   2. mise is installed but this checkout has no pin, so `mise exec` passes
#      straight through to whatever is on PATH.
#   3. mise resolves flutter to something outside its own installs — a system
#      or Homebrew SDK reached through a shim, which looks identical in every
#      log line it will ever print.
#
# Checked once per process tree, not per call: `mise which flutter`
# costs 0.02 s, which is nothing once and something across a hundred calls.
require_mise() {
  [[ -n ${DPIP_MISE_CHECKED:-} ]] && return 0

  if ! command -v mise >/dev/null 2>&1; then
    cat >&2 <<'EOF'

  mise is not installed, and this repository does not build without it.

  Flutter and Dart are pinned in mise.toml so that CI and every machine use
  one version. Without it there is nothing to pin against, and a build off
  the wrong SDK looks exactly like a build off the right one.

      curl https://mise.run | sh          # https://mise.jdx.dev
      mise install                        # from this directory

EOF
    exit 1
  fi

  local root
  root="$(repo_root)"
  if [[ ! -f $root/mise.toml && ! -f $root/.mise.toml ]]; then
    printf '\n  No mise.toml in %s — nothing pins the toolchain here.\n\n' "$root" >&2
    exit 1
  fi

  # `mise which`, not `mise exec -- command -v`. `command` is a shell builtin,
  # and mise execs directly rather than through a shell — macOS happens to ship
  # /usr/bin/command as a real executable and Linux does not, so the probe
  # passed on a laptop and reported "the SDK is not installed" on every Linux
  # runner. Which is precisely the kind of works-here-fails-there this function
  # exists to stop.
  local resolved
  resolved="$(cd "$root" && mise which flutter 2>/dev/null || true)"
  if [[ -z $resolved ]]; then
    cat >&2 <<'EOF'

  mise knows the pin but cannot resolve flutter (`mise which flutter` answered
  nothing). The SDK is probably not installed:

      mise install

EOF
    exit 1
  fi

  # The one that hides. `mise exec` happily forwards to a system SDK when the
  # tool is not actually installed under mise, and every later line of output
  # is identical either way.
  local owned
  owned="$(cd "$root" && mise where flutter 2>/dev/null || true)"

  # Git Bash receives Windows paths with backslashes from mise. Normalize both
  # sides before checking containment; otherwise a valid child path is rejected
  # because the POSIX glob below only matches `/` separators.
  local resolved_norm="${resolved//\\//}"
  local owned_norm="${owned//\\//}"
  resolved_norm="${resolved_norm%/}"
  owned_norm="${owned_norm%/}"
  # Windows paths are case-insensitive, and mise and PATH need not agree on
  # the drive letter's case. Elsewhere a case difference is a different path.
  if is_windows; then
    resolved_norm="$(printf '%s' "$resolved_norm" | tr '[:upper:]' '[:lower:]')"
    owned_norm="$(printf '%s' "$owned_norm" | tr '[:upper:]' '[:lower:]')"
  fi
  if [[ -z $owned || $resolved_norm != "$owned_norm"/* ]]; then
    printf '\n  flutter resolves to %s\n' "$resolved" >&2
    printf '  which is not inside mise (%s).\n\n' "${owned:-not installed}" >&2
    printf '  Run `mise install` from %s.\n\n' "$root" >&2
    exit 1
  fi

  export DPIP_MISE_CHECKED=1

  # The pinned SDK carries repo-owned patches (tool/patches). Applied here, at
  # the one gate every toolchain call already passes through, so no script and
  # no machine can be the one that forgot. Silent unless it changes something.
  "$root/tool/internal/apply_sdk_patches.sh"
}

# `flutter`/`dart`/anything else, on the pinned toolchain.
#
# `mise exec` re-reads mise.toml every time, which is the whole point: this is
# the only place in the repo that names the toolchain, so there is one line to
# get wrong instead of one per script.
#
# Git's own variables are cleared for the toolchain. A hook runs with
# `GIT_DIR` set — in a linked worktree it always is — and the Flutter tool works
# out its own version by running git inside the SDK: with `GIT_DIR` inherited
# that git reads *this* repository instead, so Flutter announced itself as
# `2.5.501-0.0.pre` from DPIP's oldest tag and every `pub get` in a pre-push
# from a worktree failed to resolve.
#
# A subshell's `unset`, not `env -u`: `env` runs binaries only, so it would
# step past a `mise` shell function, which is how the tool tests stand it in.
pinned() {
  require_mise
  (
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR \
      GIT_OBJECT_DIRECTORY GIT_PREFIX
    mise exec -- "$@"
  )
}

# A step banner, so a script that runs four commands says which one failed.
step() { printf '\n\033[1m▸ %s\033[0m\n' "$*" >&2; }

# ── Content-hash cache ──────────────────────────────────────────────────────
#
# Frequent commits re-run the same analyze and the same 1400 tests over an
# unchanged tree. The answer only depends on the files the check reads, so it
# is keyed on their contents: change one byte anywhere in the input set and the
# key changes and the check runs; change nothing and the previous answer stands.
#
# Deliberately content, not mtime. A `dart format` pass, a branch switch, or a
# checkout all bump mtimes without changing what the code says, and a cache
# that re-runs the whole suite after `git switch` is a cache nobody trusts.
#
# Only successes are stored. Repeating a failure is cheap; hiding one is not.

# Where stamps live: inside .git, so nothing has to gitignore it, `flutter
# clean` cannot reach it, and it is per-clone.
cache_dir() { printf '%s/dpip-checks' "$(git rev-parse --git-dir)"; }

# The SHA-256 command, as an array rather than a function so that xargs can
# run it: a shell function does not exist in xargs' child process. macOS and
# Linux have `shasum`; Git Bash on Windows may have only `sha256sum`. Both
# print `<digest>  <path>`.
if command -v shasum >/dev/null 2>&1; then
  SHA256=(shasum -a 256)
elif command -v sha256sum >/dev/null 2>&1; then
  SHA256=(sha256sum)
else
  SHA256=()
fi

# Fails when there is no SHA-256 command: with an empty SHA256, `xargs` would
# run `echo` instead and every cache key would silently be a list of names.
require_sha256() {
  ((${#SHA256[@]})) && return 0
  printf 'error: no SHA-256 utility found (shasum or sha256sum)\n' >&2
  return 127
}

# A hash of every tracked and every untracked-but-not-ignored file under the
# given paths — contents *and* names, so a rename or a deletion also invalidates.
# One xargs batch, not one process per file: measured at 0.18 s over 1,265
# files, where a process per file took 12 s on macOS (`shasum` is Perl).
cache_key() {
  require_sha256 || return
  local files
  files="$(git ls-files -co --exclude-standard -- "$@" | LC_ALL=C sort)"
  [[ -z $files ]] && { printf 'empty'; return; }
  printf '%s' "$files" | tr '\n' '\0' | xargs -0 "${SHA256[@]}" |
    "${SHA256[@]}" | cut -d' ' -f1
}

# What each cached step reads. Anything a step's result depends on has to be in
# its list, or the cache will happily hand back an answer about a file that has
# since changed — the one failure mode of a cache like this, and a silent one.
#
# Here rather than in tool/check.sh because two scripts key on them: the gate,
# and tool/dev/coverage.sh. Two copies of this list would be two lists by the
# next edit.
CODE_INPUTS=(
  lib test tool packages
  pubspec.yaml pubspec.lock analysis_options.yaml l10n.yaml build.yaml
)
TEST_INPUTS=("${CODE_INPUTS[@]}" assets shaders)

# cached <name> <key> <command...>
#
# `DPIP_NO_CACHE=1` forces a run — for when you suspect the cache itself, which
# is the one thing a cache can never tell you.
cached() {
  local name="$1" key="$2"
  shift 2
  local dir stamp
  dir="$(cache_dir)"
  stamp="$dir/$name-$key"

  if [[ -z ${DPIP_NO_CACHE:-} && -f $stamp ]]; then
    printf '  cached — unchanged since %s\n' "$(cat "$stamp")" >&2
    return 0
  fi

  "$@" || return $?

  mkdir -p "$dir"
  date '+%Y-%m-%d %H:%M' >"$stamp"

  # Keep the last few keys per check, not just the newest. Editing a file and
  # reverting it — a rebase, a stash pop, `git checkout -- .`, or simply trying
  # something and undoing it — lands back on a state that was already proven,
  # and with one stamp per check that costs a full re-run every time.
  # Stamps are empty-ish files, so the ceiling is arbitrary and generous.
  local -a old_stamps=()
  while IFS= read -r f; do old_stamps+=("$f"); done < <(
    ls -t "$dir/$name-"* 2>/dev/null | tail -n +9
  )
  ((${#old_stamps[@]} > 0)) && rm -f "${old_stamps[@]}"
  return 0
}
