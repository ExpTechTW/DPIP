#!/usr/bin/env bash
# Build the year-review picture renderer and vendor it into native/.
#
#     tool/dev/build_review_picture.sh <dpip-review-pic checkout>
#
# macOS only: the iOS slices need Xcode. The Rust toolchain comes from the
# checkout's own rust-toolchain.toml, and the NDK is the one Flutter pins.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

if [[ $# != 1 || ! -f $1/include/dpip_review_pic.h ]]; then
  printf 'Usage: %s <dpip-review-pic checkout>\n' "$0" >&2
  exit 2
fi
checkout="$(cd "$1" && pwd -P)"
output="$PWD/native/dpip_review_pic"
exports="$PWD/ios/Flutter/ReportPictureExports.txt"
work="$(mktemp -d "${TMPDIR:-/tmp}/dpip-drp.XXXXXX")"

sdk="$(pinned bash -c 'printf %s "${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"')"
llvm="$sdk/ndk/28.2.13676358/toolchains/llvm/prebuilt/darwin-x86_64/bin"
[[ -x $llvm/aarch64-linux-android26-clang ]] || {
  printf 'NDK 28.2.13676358 is not installed in %s\n' "$sdk" >&2
  exit 1
}

# A RUSTUP_TOOLCHAIN in the shell would override the checkout's pin.
unset RUSTUP_TOOLCHAIN
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$llvm/aarch64-linux-android26-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$llvm/x86_64-linux-android26-clang"
export IPHONEOS_DEPLOYMENT_TARGET=15.0
targets=(aarch64-linux-android x86_64-linux-android
  aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios)
(
  cd "$checkout"
  rustup target add "${targets[@]}"
  cargo build --locked --release --lib "${targets[@]/#/--target=}"
)
built="$checkout/target"

android() {
  local triple="$1" abi="$2"
  mkdir -p "$output/android/$abi"
  "$llvm/llvm-strip" --strip-unneeded \
    -o "$output/android/$abi/libdpip_review_pic.so" \
    "$built/$triple/release/libdpip_review_pic.so"
}
android aarch64-linux-android arm64-v8a
android x86_64-linux-android x86_64

# One prelinked object per architecture that exports only the C ABI. It keeps
# this library's Rust runtime out of the app's symbol table, where the
# earthquake renderer has its own, and is a seventh of the archive's size.
#
# The one exception is Rust's exception personality. An iOS executable can hold
# only three of those (C++, Objective-C and one more), and the earthquake
# renderer brings the same one, so this copy is weak and gives way to it.
grep '^_drp_' "$exports" > "$work/symbols"
{ cat "$work/symbols"; echo _rust_eh_personality; } > "$work/visible"
roots=()
while IFS= read -r symbol; do roots+=(-u "$symbol"); done < "$work/symbols"
prelink() {
  local triple="$1" arch="$2" platform="$3"
  xcrun ld -r -arch "$arch" -platform_version "$platform" 15.0 15.0 \
    "${roots[@]}" -exported_symbols_list "$work/visible" \
    "$built/$triple/release/libdpip_review_pic.a" -o "$work/$triple.o"
  "$llvm/llvm-objcopy" --weaken-symbol=_rust_eh_personality "$work/$triple.o"
  # -D: no timestamps, so an unchanged source gives unchanged bytes.
  xcrun libtool -static -D -o "$work/$triple.a" "$work/$triple.o"
}
prelink aarch64-apple-ios arm64 ios
prelink aarch64-apple-ios-sim arm64 ios-simulator
prelink x86_64-apple-ios x86_64 ios-simulator
mkdir -p "$output/ios/ios-arm64" "$output/ios/ios-arm64_x86_64-simulator"
cp "$work/aarch64-apple-ios.a" "$output/ios/ios-arm64/libdpip_review_pic.a"
xcrun lipo -create "$work/aarch64-apple-ios-sim.a" "$work/x86_64-apple-ios.a" \
  -output "$output/ios/ios-arm64_x86_64-simulator/libdpip_review_pic.a"

(
  cd "$output"
  find android ios -type f | LC_ALL=C sort | xargs shasum -a 256 > SHA256SUMS
  cat SHA256SUMS
)
