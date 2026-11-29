#!/usr/bin/env bash
# Verify the standalone APK, the Play input, and the universal and split APKs made from that input.
source "$(dirname "${BASH_SOURCE[0]}")/../dev/_lib.sh"
cd "$(repo_root)"
if [[ $# != 4 ]]; then
  printf 'Usage: %s <APK> <AAB> <production stage> <zipalign>\n' "$0" >&2
  exit 2
fi
apk="$1" bundle="$2" stage="$3" zipalign="$4"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/dpip-eqr-bundle.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT

bundletool_version=1.18.3
bundletool_hash=a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29
jar=${DPIP_BUNDLETOOL_JAR:-"$scratch/bundletool.jar"}
if [[ -z ${DPIP_BUNDLETOOL_JAR:-} ]]; then
  curl --proto '=https' -fsSL --retry 3 --max-time 300 -o "$jar" \
    "https://github.com/google/bundletool/releases/download/$bundletool_version/bundletool-all-$bundletool_version.jar"
fi
require_sha256
actual="$("${SHA256[@]}" "$jar" | cut -d' ' -f1)"
[[ $actual == "$bundletool_hash" ]] || { printf 'Unapproved bundletool JAR\n' >&2; exit 1; }

tool/dev/verify_report_picture_package.sh android "$apk" "$stage" "$zipalign"
tool/dev/verify_report_picture_package.sh aab "$bundle" "$stage" "$jar"
java -jar "$jar" build-apks --bundle="$bundle" --output="$scratch/bundle.apks" --mode=universal
unzip -p "$scratch/bundle.apks" universal.apk > "$scratch/universal.apk"
tool/dev/verify_report_picture_package.sh android "$scratch/universal.apk" "$stage" "$zipalign"
java -jar "$jar" build-apks --bundle="$bundle" --output="$scratch/split.apks"
tool/dev/verify_report_picture_package.sh apks "$scratch/split.apks" "$stage" "$zipalign"
