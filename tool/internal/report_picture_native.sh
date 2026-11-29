#!/usr/bin/env bash
# Sourced by the native build and launch scripts from the DPIP repository root.
eqr_revision=068ce56bab03ccc00b245c613ce4c13002f4ed9a
eqr_tree=ef03fbf29b08cbeaf8108ebab1bf846ab2c25e3e

eqr_manifest_hash() {
  case "$1" in
    production) printf '%s\n' 50ba1fce0ca584ae8f850be6c3f9bed6287e30738075ad2dd1d4ddf34e81b52c ;;
    qa) printf '%s\n' 0d46280281490a2a56423755dbbf9403f2379cde82d3e5471773bccf4f85dca9 ;;
    *) return 2 ;;
  esac
}

eqr_android_llvm() {
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
  printf '%s/ndk/28.2.13676358/toolchains/llvm/prebuilt/darwin-x86_64/bin\n' "$sdk"
}

eqr_stage() {
  local checkout="$1" profile="$2" candidate="$3" trusted="$4" stage="$5"
  local tree manifest_hash
  tree="$(git -C "$checkout" rev-parse "$eqr_revision^{tree}")" || return
  if [[ $tree != "$eqr_tree" ]]; then
    printf 'Wrong report renderer source tree: %s\n' "$tree" >&2
    return 1
  fi
  manifest_hash="$(eqr_manifest_hash "$profile")" || return
  python3 - "$checkout" "$eqr_revision" "$profile" "$candidate" "$trusted" \
    "$manifest_hash" "$(eqr_android_llvm)" "$stage" <<'PY'
import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path

checkout, revision, profile, candidate, trusted, digest, llvm, stage = sys.argv[1:]
manifest = Path(trusted).resolve()
if Path(candidate).resolve() in manifest.parents:
    sys.exit("Trusted report renderer manifest must be outside the package")
contents = manifest.read_bytes()
if hashlib.sha256(contents).hexdigest() != digest:
    sys.exit(f"Unapproved report renderer manifest for {profile}")

script = "scripts/verify-native-artifacts.py"
source = subprocess.check_output(["git", "-C", checkout, "show", f"{revision}:{script}"])
path = str(Path(checkout, script))
# Give the pinned verifier the same bytes whose digest was checked above.
with tempfile.TemporaryDirectory(prefix="dpip-eqr-trust-") as directory:
    verified_manifest = Path(directory, "manifest.json")
    verified_manifest.write_bytes(contents)
    sys.argv = [path, "stage", "--revision", revision, "--profile", profile,
                "--package", candidate, "--trusted-manifest", str(verified_manifest),
                "--android-llvm", llvm, "--stage-root", stage]
    exec(compile(source, path, "exec"), {"__file__": path, "__name__": "__main__"})
PY
}

eqr_stage_fonts() {
  # Both profiles use the same three verified fonts. Replace individual assets
  # atomically so another build cannot read a partial file.
  python3 - "$1" <<'PY'
import os
import shutil
import sys
import tempfile
from pathlib import Path

package = Path(sys.argv[1])
assets = Path("assets/fonts/report")
files = {p.name: p for p in (package / "fonts").glob("*.ttf")}
files["third-party-notices.txt"] = package / "third-party-notices.txt"
files["rust-library-copyright.html"] = package / "COPYRIGHT-library.html"
for name, source in files.items():
    destination = assets / name
    if destination.is_file() and destination.read_bytes() == source.read_bytes():
        continue
    with tempfile.NamedTemporaryFile(dir=assets, prefix=".eqr-", delete=False) as temporary:
        with source.open("rb") as stream:
            shutil.copyfileobj(stream, temporary)
    os.replace(temporary.name, destination)
PY
}

eqr_xcode_config() {
  local package="$1" prefix=DPIP_EQR_PRODUCTION framework=EqReportPic stem=libeq_report_pic
  if [[ ${package##*/} == qa ]]; then
    prefix=DPIP_EQR_QA
    framework=EqReportPicStoryQA
    stem=libeq_report_pic_story_qa
  fi
  printf '%s_ROOT = %s\n' "$prefix" "$package"
  printf '%s_LINK = -Wl,-force_load,"$(%s_ROOT)/ios/%s.xcframework/$(DPIP_EQR_SLICE)/%s.a" -Wl,-export_dynamic' \
    "$prefix" "$prefix" "$framework" "$stem"
  python3 - "$package/manifest.json" "$prefix" <<'PY'
import json
import sys
from pathlib import Path

manifest = Path(sys.argv[1])
prefix = sys.argv[2]
symbols = [f"_{symbol}" for symbol in json.loads(manifest.read_bytes())["symbols"]]
for symbol in symbols:
    print(f" -Wl,-u,{symbol}", end="")
print()

if prefix == "DPIP_EQR_PRODUCTION":
    # Xcode strips the linked executable again when it creates an archive.
    keep = manifest.parent.parent / "strip-keep-symbols.txt"
    keep.write_text("".join(f"{symbol}\n" for symbol in symbols), encoding="utf-8")
    print(f'{prefix}_STRIP_FLAGS = -s "{keep}"')
PY
}
