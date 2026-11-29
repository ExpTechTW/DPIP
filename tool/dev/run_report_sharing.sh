#!/usr/bin/env bash
# Stage a freshly verified renderer and start the normal report detail flow.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"
source tool/internal/report_picture_native.sh

platform="${1:-}"
profile="${2:-}"
if [[ $# -lt 3 || ! $platform =~ ^(ios|android)$ || ! $profile =~ ^(production|qa)$ ||
      ( $profile == qa && $# -lt 6 ) ]]; then
  printf 'Usage: %s {ios|android} production <device ID> [run arguments]\n' "$0" >&2
  printf '       %s {ios|android} qa <device ID> <Rust checkout> <package> <trusted manifest> [run arguments]\n' "$0" >&2
  exit 2
fi
device="$3"
shift 3
if [[ $profile == qa ]]; then
  checkout="$1" candidate="$2" trusted="$3"
  shift 3
fi

for argument in "$@"; do
  case "$argument" in
    --flavor|--flavor=*|-d|--device-id|--device-id=*)
      printf 'The launcher selects the device and flavor.\n' >&2
      exit 2 ;;
    --profile|--release)
      if [[ $profile == qa ]]; then
        printf 'Story QA is a debug-only configuration.\n' >&2
        exit 2
      fi ;;
  esac
done
flavor=production
story_qa=false
if [[ $profile == qa ]]; then
  mkdir -p native/eq_report_pic/staging
  stage="$(mktemp -d "$(pwd -P)/native/eq_report_pic/staging/$platform-qa.XXXXXX")"
  eqr_stage "$(cd "$checkout" && pwd -P)" qa "$candidate" "$trusted" "$stage"
  export DPIP_EQR_QA_STAGE="$stage/qa"
  if [[ $platform == ios ]]; then
    export XCODE_XCCONFIG_FILE="$stage/link.xcconfig"
    eqr_qa_xcode_config "$DPIP_EQR_QA_STAGE" > "$XCODE_XCCONFIG_FILE"
  fi
  printf 'Report renderer QA staging: %s\n' "$stage" >&2
  flavor=storyqa
  story_qa=true
fi

exec tool/run.sh --flavor "$flavor" -d "$device" "$@" \
  --dart-define="DPIP_EQR_STORY_QA=$story_qa" \
  --dart-define="DPIP_EQR_REVISION=$eqr_revision" \
  --dart-define="DPIP_EQR_MANIFEST_SHA256=$(eqr_manifest_hash "$profile")"
