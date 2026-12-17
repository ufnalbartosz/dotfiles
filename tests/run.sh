#!/bin/sh
# Run every tests/test_*.sh (or the ones named) and report PASS/FAIL per file.
# Each file has a hard deadline (TEST_DEADLINE seconds, default 600): a file that
# runs longer is stopped and reported as FAIL, so the suite cannot hang.
# Usage: sh tests/run.sh [test_name.sh ...]
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
cd "$(dirname "$0")" || exit 1
[ "$#" -gt 0 ] || set -- test_*.sh
deadline=${TEST_DEADLINE:-600}
status=0
for t in "$@"; do
    start=$(date +%s)
    if out=$(run_with_deadline "$deadline" sh "$t" 2>&1); then
        echo "PASS $t ($(($(date +%s) - start))s)"
    else
        echo "FAIL $t ($(($(date +%s) - start))s)"
        printf '%s\n' "$out" | grep -v '^ok - '
        status=1
    fi
done
exit "$status"
