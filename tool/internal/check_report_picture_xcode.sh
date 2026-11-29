#!/usr/bin/env bash
# The selected Runner configuration must agree with the linked native profile.
set -euo pipefail
cd "$SRCROOT/.."

if [[ ${DPIP_EQR_PROFILE:-production} == qa ]]; then
  if [[ -z ${DPIP_EQR_QA_ROOT:-} ||
        ! -s "$DPIP_EQR_QA_ROOT/ios/EqReportPicStoryQA.xcframework/$DPIP_EQR_SLICE/libeq_report_pic_story_qa.a" ]]; then
    printf 'error: Story QA requires a verified QA native stage. Use tool/dev/run_report_sharing.sh.\n' >&2
    exit 1
  fi
else
  if [[ -n ${DPIP_EQR_QA_ROOT:-} ]]; then
    printf 'error: The production configuration rejects the Story QA native stage.\n' >&2
    exit 1
  fi
fi

if ! python3 tool/internal/verify_report_picture_package.py vendored; then
  printf 'error: Vendored production report renderer verification failed.\n' >&2
  exit 1
fi
