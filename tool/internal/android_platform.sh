#!/usr/bin/env bash
# Installs the Android SDK platform the app module compiles against, when the
# SDK does not have it yet:
#
#     tool/internal/android_platform.sh
#
# The app module's `compileSdk` (android/app/build.gradle.kts) is ahead of
# Flutter's default, for the Android 17 Live Update layout, and a runner's
# preinstalled SDK cannot be counted on to carry a platform that new. The CI
# jobs that compile the app call this first rather than leaving it to AGP's
# implicit download, which depends on the SDK directory being writable and
# says nothing when it is not. The level is read from the build file, so the
# two cannot drift; an installed platform costs one directory check.
source "$(dirname "${BASH_SOURCE[0]}")/../dev/_lib.sh"
cd "$(repo_root)"

level="$(sed -n 's/^ *compileSdk = \([0-9][0-9]*\)$/\1/p' android/app/build.gradle.kts)"
if [[ -z $level ]]; then
  echo "android/app/build.gradle.kts has no numeric compileSdk to install" >&2
  exit 1
fi

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z $sdk ]]; then
  echo "ANDROID_HOME is not set — no Android SDK to install into" >&2
  exit 1
fi

# From API 37 the SDK names its platforms with the minor version.
for name in "android-$level.0" "android-$level"; do
  if [[ -f "$sdk/platforms/$name/android.jar" ]]; then
    exit 0
  fi
done

step "Installing platforms;android-$level.0"
# `yes` answers a licence prompt if there is one, and is cut off by SIGPIPE
# when sdkmanager stops reading; `|| true` keeps that from failing the pipe.
{ yes || true; } | "$sdk/cmdline-tools/latest/bin/sdkmanager" \
  --install "platforms;android-$level.0" >/dev/null
