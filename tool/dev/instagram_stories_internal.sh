#!/usr/bin/env bash
# Build or launch a local-only Instagram Stories validation build using the
# production renderer and the existing platform signing configuration.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

case "${1:-}" in
  ios|android|android-debug|android-profile|bundle)
    target="$1"
    shift
    command=(tool/dev/build.sh "$target")
    ;;
  run)
    shift
    command=(tool/run.sh)
    ;;
  *)
    printf 'Usage: %s {ios|android|android-debug|android-profile|bundle|run} [arguments]\n' "$0" >&2
    exit 2
    ;;
esac

for argument in "$@"; do
  case "$argument" in
    --flavor|--flavor=*|--dart-define=DPIP_INSTAGRAM_STORIES_INTERNAL=*|DPIP_INSTAGRAM_STORIES_INTERNAL=*)
      printf 'This launcher sets the production flavor and Instagram Stories opt-in.\n' >&2
      exit 2 ;;
  esac
done

export XCODE_XCCONFIG_FILE="$(pwd -P)/ios/Flutter/InstagramStoriesInternal.xcconfig"
exec "${command[@]}" --flavor production "$@" --dart-define=DPIP_INSTAGRAM_STORIES_INTERNAL=true
