#!/usr/bin/env bash
# Sourced by the native build and launch scripts from the DPIP repository root.
eqr_identity="$(python3 tool/internal/verify_report_picture_package.py identity)" || return
read -r eqr_revision eqr_tree eqr_production_manifest eqr_qa_manifest <<< "$eqr_identity"

eqr_manifest_hash() {
  case "$1" in
    production) printf '%s\n' "$eqr_production_manifest" ;;
    qa) printf '%s\n' "$eqr_qa_manifest" ;;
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

eqr_qa_xcode_config() {
  local package="$1"
  printf 'DPIP_EQR_QA_ROOT = %s\n' "$package"
  printf '%s' 'DPIP_EQR_QA_LINK = -Wl,-force_load,"$(DPIP_EQR_QA_ROOT)/ios/EqReportPicStoryQA.xcframework/$(DPIP_EQR_SLICE)/libeq_report_pic_story_qa.a" -Wl,-export_dynamic'
  python3 - "$package/manifest.json" <<'PYTHON'
import json
import sys
from pathlib import Path

for symbol in json.loads(Path(sys.argv[1]).read_bytes())["symbols"]:
    print(f" -Wl,-u,_{symbol}", end="")
print()
PYTHON
}
