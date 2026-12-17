#!/bin/sh
# Tests for mac/cmux/cmux-sleep-sync (cmux 2): count working agents, decide the
# pmset change. Dry-run mode with stub cmux and pmset; never touches real sleep.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if ! command -v bash >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
    pass "skipped: needs bash and jq"
    done_testing
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/stub" "$tmp/home"
cat >"$tmp/stub/cmux" <<'EOF'
#!/bin/sh
[ "$1 $2" = "agent list" ] && printf '%s\n' "$STUB_AGENTS"
EOF
cat >"$tmp/stub/pmset" <<'EOF'
#!/bin/sh
printf ' SleepDisabled\t\t%s\n' "$STUB_SD"
EOF
chmod +x "$tmp/stub/cmux" "$tmp/stub/pmset"

# sync <agents-json> <SleepDisabled>: run a dry run, print what it would do.
sync() {
    STUB_AGENTS=$1 STUB_SD=$2 HOME="$tmp/home" CMUX_SLEEP_SYNC_CMUX="$tmp/stub/cmux" \
        CMUX_SLEEP_SYNC_PMSET="$tmp/stub/pmset" CMUX_SLEEP_SYNC_JQ="$(command -v jq)" \
        bash "$REPO/mac/cmux/cmux-sleep-sync" --dry-run
}

working='[{"status":"working"},{"status":"idle"}]'
idle='[{"status":"idle"},{"status":"needs-input"}]'

out=$(sync "$working" 0)
assert_contains "$out" "disablesleep 1" "a working agent disables sleep"
assert_contains "$out" "running=1" "only working agents count"

out=$(sync "$idle" 1)
assert_eq 0 "$(printf '%s\n' "$out" | grep -c disablesleep)" "sleep disabled by hand is left alone"

mkdir -p "$tmp/home/.local/state/cmux-sleep-sync"
touch "$tmp/home/.local/state/cmux-sleep-sync/owned"
out=$(sync "$idle" 1)
assert_contains "$out" "disablesleep 0" "no agents working: re-enables sleep it disabled itself"

out=$(sync "" 0)
assert_contains "$out" "running=0" "cmux not answering counts as no agents"

done_testing
