#!/usr/bin/env bash
# Rewrites the shared Live Activity / Live Update test vectors:
#
#     tool/gen/live_activity_vectors.sh
#
# test/fixtures/live_activity/payload_vectors.json is read by the notify server
# (Go), the iOS widget (Swift) and this app (Dart, Kotlin), so it is generated
# rather than typed. The generator is the test that checks it,
# test/tool/live_activity_vectors_test.dart: the spec's vectors and display are
# written out there, and the local intensity and S-wave arrival are computed by
# the app's real estimateLocalShaking over the bundled travel-time table. Run
# this after changing either, and commit the JSON with it; the ordinary test run
# fails while the file and the generator disagree.
source "$(dirname "${BASH_SOURCE[0]}")/../dev/_lib.sh"
cd "$(repo_root)"

DPIP_WRITE_LIVE_ACTIVITY_VECTORS=1 pinned flutter test test/tool/live_activity_vectors_test.dart
