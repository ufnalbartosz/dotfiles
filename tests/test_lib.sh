#!/bin/sh
# Tests for tests/lib.sh: run_with_deadline bounds a command and everything it started.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

run_with_deadline 10 true
assert_eq 0 "$?" "a command that finishes keeps status 0"
run_with_deadline 10 sh -c 'exit 3'
assert_eq 3 "$?" "a command that finishes keeps its status"

t0=$(date +%s)
out=$(run_with_deadline 1 sleep 30 2>&1)
status=$?
assert_eq 124 "$status" "a command past its deadline returns 124"
assert_contains "$out" "deadline: stopped after 1s: sleep 30" "the stop is reported"

# A child that outlives its parent would hold $(...) open: the whole group is stopped.
out=$(run_with_deadline 1 sh -c 'sleep 30 & sleep 30; echo never' 2>/dev/null)
assert_eq "" "$out" "the command's children are stopped too"
elapsed=$(($(date +%s) - t0))
assert_eq 1 "$([ "$elapsed" -lt 10 ] && echo 1 || echo 0)" "both stops took under 10 s (took ${elapsed}s)"

done_testing
