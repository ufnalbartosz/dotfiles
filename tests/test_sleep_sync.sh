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
# Stub cmux. STUB_AGENT_CALLER=1 acts like cmux 2 inside a Chief/acpmux agent session:
# it refuses --all-sessions (exit 1, error JSON) and answers only a plain list.
cat >"$tmp/stub/cmux" <<'EOF'
#!/bin/sh
[ "$1 $2" = "agent list" ] || exit 0
if [ "$3" = --all-sessions ] && [ -n "${STUB_AGENT_CALLER:-}" ]; then
    echo '{"code":"origin.forbidden","message":"--all-sessions is refused for an agent caller"}'
    exit 1
fi
[ -n "${STUB_FAIL:-}" ] && exit 1
printf '%s\n' "$STUB_AGENTS"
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

# Inside an agent session cmux refuses --all-sessions: the script must not die
# silently (set -e + pipefail did), but count the agents it can see.
rm -f "$tmp/home/.local/state/cmux-sleep-sync/owned"
out=$(STUB_AGENT_CALLER=1 sync "$working" 0)
assert_contains "$out" "disablesleep 1" "agent caller: falls back to the plain agent list"
assert_contains "$out" "running=1" "agent caller: counts the working agents it sees"

# cmux failing outright: log it and leave sleep alone, even sleep it disabled itself.
log="$tmp/home/Library/Logs/cmux-sleep-sync.log"
touch "$tmp/home/.local/state/cmux-sleep-sync/owned"
out=$(STUB_FAIL=1 sync "" 1)
assert_eq 0 "$(printf '%s\n' "$out" | grep -c disablesleep)" "cmux failing changes nothing"
assert_contains "$(cat "$log")" "cmux agent list failed" "cmux failing is logged"

# The hook: keep-awake.sh runs the linked script; CMUX_SLEEP_SYNC_DRY_RUN reaches it,
# and the dry run writes its decision to the log.
mkdir -p "$tmp/home/.local/bin"
ln -sf "$REPO/mac/cmux/cmux-sleep-sync" "$tmp/home/.local/bin/cmux-sleep-sync"
rm -f "$log"
echo '{}' | STUB_AGENTS='[{"status":"working"}]' STUB_SD=0 STUB_AGENT_CALLER=1 HOME="$tmp/home" \
    CMUX_SLEEP_SYNC_CMUX="$tmp/stub/cmux" CMUX_SLEEP_SYNC_PMSET="$tmp/stub/pmset" \
    CMUX_SLEEP_SYNC_JQ="$(command -v jq)" CMUX_SLEEP_SYNC_DRY_RUN=1 \
    sh "$REPO/claude-plugin/plugins/cmux/hooks/keep-awake.sh"
assert_contains "$(cat "$log" 2>/dev/null)" "dry-run: running=1 SleepDisabled=0 would disablesleep 1" "hook runs sleep-sync and it logs"

done_testing
