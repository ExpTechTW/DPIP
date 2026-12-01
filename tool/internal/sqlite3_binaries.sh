#!/usr/bin/env bash
# SQLite's prebuilt libraries, fetched and verified before a build asks for
# them:
#
#     tool/internal/sqlite3_binaries.sh android host
#     tool/internal/sqlite3_binaries.sh ios ios-simulator
#
#   android         arm, arm64 and x64: what an APK or an AAB packs, debug too
#   ios             a device
#   ios-simulator   both simulator architectures
#   host            this machine's own OS and architecture: what `flutter test`
#                   loads
#
# `package:sqlite3` has a build hook that downloads a prebuilt libsqlite3 from
# the package's GitHub release and checks it against a SHA-256 the published
# package carries. It tries once. In CI that one download sometimes comes back
# wrong, a different wrong hash each time (runs 46507007087 and 46541919560),
# and the build stops at `Target build_hooks failed`.
#
# The hook keeps what it downloaded in
# .dart_tool/hooks_runner/shared/sqlite3/build/download-<first 8 of the hash>/
# and reuses a file there whose SHA-256 is the pinned one; Flutter's sweep of
# stale build outputs spares that directory. This puts the files there first,
# so the hook finds them and downloads nothing. Nothing about verification changes: every file is checked
# against the package's own pinned hash before it is moved in, and the hook
# checks it again when it reuses it. A file that does not match is never kept,
# here or there.
#
# The hashes are read from the resolved package, not copied here:
# pubspec.lock pins the package archive, the archive pins
# lib/src/hook/asset_hashes.dart, and that pins the libraries. So a sqlite3 bump
# needs nothing here unless the hook moves its cache, and a moved cache fails
# below rather than leaving the hook to download alone again unnoticed.
#
# CI only, after `tool/dev/deps.sh`. A local build has a .dart_tool that keeps
# the files from the first build on, and nothing calls this for it.
source "$(dirname "${BASH_SOURCE[0]}")/../dev/_lib.sh"
cd "$(repo_root)"
require_sha256

if (($# == 0)); then
  printf 'usage: tool/internal/sqlite3_binaries.sh {android|ios|ios-simulator|host}...\n' >&2
  exit 2
fi

fail() {
  {
    printf '\n'
    printf '  %s\n' "$@"
    printf '\n'
  } >&2
  exit 1
}

# Where pub resolved the package. A hosted package's rootUri is an absolute
# file: URI, a path dependency's is relative to .dart_tool/.
config=.dart_tool/package_config.json
[[ -f $config ]] || fail "No $config — run tool/dev/deps.sh first."
package="$(python3 -I - "$config" <<'EOF'
import json, pathlib, sys, urllib.parse, urllib.request
config = pathlib.Path(sys.argv[1]).resolve()
for entry in json.loads(config.read_text())["packages"]:
    if entry["name"] == "sqlite3":
        uri = urllib.parse.urlparse(entry["rootUri"])
        if uri.scheme == "file":
            print(urllib.request.url2pathname(uri.path))
        else:
            print((config.parent / entry["rootUri"]).resolve())
EOF
)"
[[ -n $package ]] || fail "package:sqlite3 is not in $config."

hashes="$package/lib/src/hook/asset_hashes.dart"
assets="$package/lib/src/hook/assets.dart"
description="$package/lib/src/hook/compile/description.dart"

# The three facts this script relies on, each checked against the package
# source rather than assumed. If one moves, the files below would be put where
# the hook no longer looks, every build would download again, and nothing would
# say so; this says so instead.
grep -qF "'download-\${contentSha256Hash.substring(0, 8)}'" "$assets" ||
  fail "$assets no longer names its download directory download-<hash>." \
    "The sqlite3 build hook caches somewhere else now: update this script."
grep -qF "r'https://github.com/simolus3/sqlite3.dart/releases/download/\$RELEASE_TAG/\$FILENAME'" "$description" ||
  fail "$description no longer downloads from the GitHub release." \
    "Update the URL in this script to match."
# A `hooks: user_defines: sqlite3:` block in pubspec.yaml can change the source
# or the URL, which this script does not read.
if grep -qE '^hooks:' pubspec.yaml; then
  fail "pubspec.yaml has a hooks: section, which can change where the sqlite3" \
    "hook gets its library. Teach this script to read it, or stop calling it."
fi

release="$(sed -n "s/^const String? releaseTag = '\(.*\)';\$/\1/p" "$hashes")"
[[ -n $release ]] || fail "No releaseTag in $hashes."
base="https://github.com/simolus3/sqlite3.dart/releases/download/$release"
shared=.dart_tool/hooks_runner/shared/sqlite3/build

files=()
for target in "$@"; do
  case "$target" in
  android) files+=(libsqlite3.{arm,arm64,x64}.android.so) ;;
  ios) files+=(libsqlite3.arm64.ios.dylib) ;;
  ios-simulator) files+=(libsqlite3.{arm64,x64}.ios_sim.dylib) ;;
  host)
    case "$(uname -s)/$(uname -m)" in
    Linux/x86_64) files+=(libsqlite3.x64.linux.so) ;;
    Linux/aarch64 | Linux/arm64) files+=(libsqlite3.arm64.linux.so) ;;
    Darwin/arm64) files+=(libsqlite3.arm64.macos.dylib) ;;
    Darwin/x86_64) files+=(libsqlite3.x64.macos.dylib) ;;
    *) fail "No prebuilt sqlite3 for $(uname -s)/$(uname -m) in this script." ;;
    esac
    ;;
  *)
    printf 'unknown target %s: one of android, ios, ios-simulator, host\n' "$target" >&2
    exit 2
    ;;
  esac
done

sha256_of() { "${SHA256[@]}" "$1" | cut -d' ' -f1; }

# A retry is the flake this script exists for, so it is reported where a CI run
# shows it, not only in the log.
warn() {
  if [[ ${GITHUB_ACTIONS:-} == true ]]; then
    printf '::warning::%s\n' "$*"
  else
    printf '  %s\n' "$*" >&2
  fi
}

tmp=
trap 'if [[ -n $tmp ]]; then rm -f "$tmp"; fi' EXIT

readonly ATTEMPTS=5
for file in "${files[@]}"; do
  sum="$(sed -n "s/^  '${file//./\\.}': '\([0-9a-f]\{64\}\)',\$/\1/p" "$hashes")"
  [[ -n $sum ]] || fail "No pinned hash for $file in $hashes."

  # The hook names the file for the OS it loads on, not for the release asset:
  # every Android ABI is libsqlite3.so, each in its own download- directory.
  dir="$shared/download-${sum:0:8}"
  dest="$dir/libsqlite3.${file##*.}"

  if [[ -f $dest ]]; then
    if [[ "$(sha256_of "$dest")" == "$sum" ]]; then
      printf '  %-34s %s  already verified\n' "$file" "${sum:0:8}"
      continue
    fi
    warn "$dest does not match the pinned hash of $file; replacing it."
    rm -f "$dest"
  fi

  mkdir -p "$dir"
  # In the destination's own directory, so the rename below is atomic and a
  # build running beside this can never find half a library.
  tmp="$(mktemp "$dir/.libsqlite3.XXXXXX")"
  ok=
  for ((attempt = 1; attempt <= ATTEMPTS; attempt++)); do
    # --fail: an error page is a failed download, not a library with the wrong
    # hash. curl's own --retry covers the transient statuses and timeouts; the
    # loop covers a body that arrived whole and wrong.
    if curl --fail --silent --show-error --location \
      --connect-timeout 20 --max-time 300 --retry 2 \
      --output "$tmp" "$base/$file"; then
      got="$(sha256_of "$tmp")"
      if [[ $got == "$sum" ]]; then
        # mktemp's 0600 would follow the file into the app bundle; the hook's
        # own download is 0644, and so is this.
        chmod 0644 "$tmp"
        mv -f "$tmp" "$dest"
        tmp=
        ok=1
        break
      fi
      warn "$file, attempt $attempt of $ATTEMPTS: SHA-256 $got, expected $sum."
    else
      warn "$file, attempt $attempt of $ATTEMPTS: download failed."
    fi
    if ((attempt < ATTEMPTS)); then
      sleep $((2 ** attempt))
    fi
  done
  [[ -n $ok ]] || fail "Could not fetch $file with its pinned SHA-256 from" \
    "$base/ after $ATTEMPTS attempts. Nothing unverified was kept."
  printf '  %-34s %s  fetched, attempt %d\n' "$file" "${sum:0:8}" "$attempt"
done
