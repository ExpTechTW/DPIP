#!/usr/bin/env bash
# Merges lcov reports into the one a single run would have written.
#
#     tool/internal/merge_lcov.sh <out> <report>...
#
# CI runs the suite in shards (`tool/dev/coverage.sh --shard K/N`), and each
# shard reports on the files it ran. Codecov is sent the merge, one upload, so
# its numbers and its checks are those of the whole suite rather than of
# whichever part arrived first.
#
# A file is in the merge if any report has it, and a line is hit if any report
# hit it: hit counts are summed per file and line, and each file's LF and LH are
# counted again from the result, the way `flutter test` counts them. A line one
# shard never loaded and another reports as missed is missed, which is what the
# full run says too.
#
# Only the records `flutter test --coverage` writes are understood: SF, DA, LF,
# LH and end_of_record. Anything else — a function or branch record, if that is
# ever switched on — stops the merge instead of being dropped, because a merge
# that silently lost them would report less than the parts did.
set -euo pipefail

if (($# < 2)); then
  printf 'usage: tool/internal/merge_lcov.sh <out> <report>...\n' >&2
  exit 2
fi

# No toolchain: this runs in a job that has none, and python3 is on every
# runner and every machine the gates already need.
python3 -I - "$@" <<'PY'
import sys

out, reports = sys.argv[1], sys.argv[2:]
hits = {}  # file -> {line: count}

for report in reports:
    current = None
    with open(report, encoding="utf-8") as lines:
        for number, line in enumerate(lines, 1):
            line = line.rstrip("\n")
            where = f"{report}:{number}"
            if line == "end_of_record":
                current = None
            elif line.startswith("SF:"):
                current = hits.setdefault(line[3:], {})
            elif line.startswith("DA:"):
                if current is None:
                    sys.exit(f"merge_lcov: {where}: DA outside a file record")
                fields = line[3:].split(",")
                try:
                    at, count = int(fields[0]), int(fields[1])
                except (IndexError, ValueError):
                    sys.exit(f"merge_lcov: {where}: malformed {line!r}")
                current[at] = current.get(at, 0) + count
            elif line.startswith(("LF:", "LH:")) or not line:
                pass  # counted again below
            else:
                sys.exit(
                    f"merge_lcov: {where}: {line.split(':')[0]!r} is not a record "
                    "this merge understands (SF, DA, LF, LH); extend it rather "
                    "than lose the data"
                )

with open(out, "w", encoding="utf-8") as merged:
    for path in sorted(hits):
        lines = hits[path]
        merged.write(f"SF:{path}\n")
        for at in sorted(lines):
            merged.write(f"DA:{at},{lines[at]}\n")
        merged.write(f"LF:{len(lines)}\n")
        merged.write(f"LH:{sum(1 for count in lines.values() if count > 0)}\n")
        merged.write("end_of_record\n")

print(f"merge_lcov: {len(reports)} reports, {len(hits)} files -> {out}", file=sys.stderr)
PY
