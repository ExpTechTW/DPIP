#!/usr/bin/env bash
# Host-side ABI and lifecycle tests with deterministic C fixtures (no Rust).
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

case "$(uname -s)" in
  Darwin) extension=dylib ;;
  Linux) extension=so ;;
  *) printf 'The report-picture ABI tests require macOS or Linux.\n' >&2; exit 2 ;;
esac
if [[ $(getconf LONG_BIT) != 64 ]]; then
  printf 'The report-picture ABI tests require a 64-bit host.\n' >&2
  exit 2
fi
fixtures="$(mktemp -d "${TMPDIR:-/tmp}/dpip-eqr-ffi.XXXXXX")"
trap 'rm -rf "$fixtures"' EXIT

build_fixture() {
  local name="$1"
  shift
  cc -shared -fPIC "$@" test/shared/seismic/report_picture_ffi_fixture.c \
    -o "$fixtures/$name.$extension"
}
build_fixture supported
build_fixture abi-1-3 -DABI=0x00010003 -DCAPS=0x310 -DWITH_OPTIONS
build_fixture story-qa -DABI=0x00010003 -DCAPS=0x31f -DWITH_OPTIONS -DWITH_STORY
build_fixture missing-4-5-symbol -DABI=0x00010003 -DCAPS=0x310
build_fixture missing-4-5-capability -DABI=0x00010003 -DWITH_OPTIONS
build_fixture v3-production -DABI=0x00010004 -DCAPS=0xb1f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-qa -DABI=0x00010004 -DCAPS=0x1b1f -DWITH_OPTIONS -DWITH_V3 -DWITH_STORY -DWITH_STORY_V3
build_fixture v3-old-minor -DABI=0x00010003 -DCAPS=0xb1f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-wrong-major -DABI=0x00020004 -DCAPS=0xb1f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-missing-capability -DABI=0x00010004 -DCAPS=0x31f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-missing-format -DABI=0x00010004 -DCAPS=0x91f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-missing-symbol -DABI=0x00010004 -DCAPS=0xb1f -DWITH_OPTIONS
build_fixture v3-missing-qa-symbol -DABI=0x00010004 -DCAPS=0x1b1f -DWITH_OPTIONS -DWITH_V3 -DWITH_STORY
# ABI 1.4 renderers predating bit 13 still support all modern formats.
build_fixture v3-modern-production -DABI=0x00010004 -DCAPS=0xf1f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-modern-qa -DABI=0x00010004 -DCAPS=0x1f1f -DWITH_OPTIONS -DWITH_V3 -DWITH_STORY -DWITH_STORY_V3
build_fixture v3-formal-production -DABI=0x00010004 -DCAPS=0x2f1f -DWITH_OPTIONS -DWITH_V3
build_fixture v3-formal-qa -DABI=0x00010004 -DCAPS=0x3f1f -DWITH_OPTIONS -DWITH_V3 -DWITH_STORY -DWITH_STORY_V3
build_fixture v3-formal-missing-symbol -DABI=0x00010004 -DCAPS=0x2f1f -DWITH_OPTIONS
build_fixture v3-formal-missing-qa-symbol -DABI=0x00010004 -DCAPS=0x3f1f -DWITH_OPTIONS -DWITH_V3 -DWITH_STORY
build_fixture v3-formal-without-qa-symbols -DABI=0x00010004 -DCAPS=0x3f1f -DWITH_OPTIONS -DWITH_V3
build_fixture missing-abi -DOMIT_ABI
build_fixture old-abi -DABI=0x00010001
build_fixture incompatible-major -DABI=0x00020002
build_fixture missing-v2-capability -DCAPS=0x100
build_fixture missing-16-9-capability -DCAPS=0x010
build_fixture missing-render -DOMIT_RENDER

pinned flutter test --flavor storyqa \
  --dart-define=DPIP_EQR_STORY_QA=true --dart-define="DPIP_EQR_FFI_FIXTURES=$fixtures" \
  test/core/platform/native_library_test.dart \
  test/shared/seismic/report_picture_test.dart \
  test/shared/seismic/eq_report_pic_bindings_test.dart "$@"
