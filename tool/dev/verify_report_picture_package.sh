#!/usr/bin/env bash
# Verify the renderer in the actual app bundle or APK, using its build stage.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

if [[ $# != 4 || ! $1 =~ ^(ios|ios-unsigned|android|aab|apks)$ ]]; then
  printf 'Usage: %s {ios|ios-unsigned|android|aab|apks} <Runner.app, APK, AAB, or .apks> <staged profile directory> <link map, zipalign, or bundletool jar>\n' "$0" >&2
  exit 2
fi
exec python3 tool/internal/verify_report_picture_package.py "$@"
