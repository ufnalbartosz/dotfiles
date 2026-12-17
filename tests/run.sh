#!/bin/sh
# Run every tests/test_*.sh (or the ones named) and report PASS/FAIL per file.
# Usage: sh tests/run.sh [test_name.sh ...]
cd "$(dirname "$0")" || exit 1
[ "$#" -gt 0 ] || set -- test_*.sh
status=0
for t in "$@"; do
    if out=$(sh "$t" 2>&1); then
        echo "PASS $t"
    else
        echo "FAIL $t"
        printf '%s\n' "$out" | grep -v '^ok - '
        status=1
    fi
done
exit "$status"
