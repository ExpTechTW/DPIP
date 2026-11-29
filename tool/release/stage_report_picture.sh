#!/usr/bin/env bash
# Verify a renderer supplied by a trusted release job before using its bytes.
source "$(dirname "${BASH_SOURCE[0]}")/../dev/_lib.sh"
cd "$(repo_root)"
source tool/internal/report_picture_native.sh

if [[ $# != 4 || ! $1 =~ ^(ios|android)$ ]]; then
  printf 'Usage: %s {ios|android} <production package> <independent manifest> <new absolute stage directory>\n' "$0" >&2
  exit 2
fi
platform="$1"
stage="$4"
[[ $stage == /* ]] || { printf 'Expected an absolute renderer stage path\n' >&2; exit 2; }
mkdir "$stage"
stage="$(cd "$stage" && pwd -P)"
package="$stage/production"
digest="$(eqr_manifest_hash production)"
python3 tool/internal/verify_report_picture_package.py stage-production \
  "$2" "$stage" "$3" "$eqr_revision" "$eqr_tree" "$digest"
eqr_stage_fonts "$package"

if [[ $platform == ios ]]; then
  {
    printf 'DPIP_EQR_REQUIRE_PRODUCTION = YES\n'
    eqr_xcode_config "$package"
  } > "$stage/link.xcconfig"
fi

if [[ -n ${GITHUB_ENV:-} ]]; then
  {
    printf 'DPIP_EQR_REQUIRE_PRODUCTION=YES\nDPIP_EQR_STAGE=%s\n' "$package"
    printf 'DPIP_EQR_REVISION=%s\nDPIP_EQR_MANIFEST_SHA256=%s\n' "$eqr_revision" "$digest"
    if [[ $platform == ios ]]; then
      printf 'XCODE_XCCONFIG_FILE=%s\n' "$stage/link.xcconfig"
    fi
  } >> "$GITHUB_ENV"
fi
