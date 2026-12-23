#!/usr/bin/env bash
# Build or launch a local-only Instagram Stories validation build using the
# production renderer and the existing platform signing configuration.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

target="${1:-}"
case "$target" in
  ios|android|android-debug|android-profile|bundle)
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

# An iOS build defaults to Release, while run defaults to Debug. Only
# local Release builds need to opt out of the Xcode symbol upload phase.
release=false
if [[ $target == ios ]]; then release=true; fi
for argument in "$@"; do
  case "$argument" in
    --debug|--profile) release=false ;;
    --release) release=true ;;
    --flavor|--flavor=*)
      printf 'This launcher sets the production flavor.\n' >&2
      exit 2 ;;
  esac
done

if [[ $release == true && ( $target == ios || $target == run ) ]]; then
  export XCODE_XCCONFIG_FILE="$(pwd -P)/ios/Flutter/InstagramStoriesInternal.xcconfig"
fi
exec "${command[@]}" --flavor production "$@"
