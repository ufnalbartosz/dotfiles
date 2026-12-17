# Shared helpers for tests/test_*.sh. Source it; end each test file with done_testing.
# shellcheck shell=sh

# shellcheck disable=SC2034 # used by the test files that source this
REPO=$(cd "$(dirname "$0")/.." && pwd -P)
failures=0

pass() { printf 'ok - %s\n' "$1"; }

fail() {
    printf 'not ok - %s\n' "$1"
    failures=$((failures + 1))
}

# assert_eq <expected> <actual> <message>
assert_eq() {
    if [ "$1" = "$2" ]; then
        pass "$3"
    else
        fail "$3"
        printf '  expected: %s\n  actual:   %s\n' "$1" "$2"
    fi
}

# assert_contains <haystack> <needle> <message>
assert_contains() {
    case "$1" in
        *"$2"*) pass "$3" ;;
        *)
            fail "$3"
            printf '  missing: %s\n  in:      %s\n' "$2" "$1"
            ;;
    esac
}

# assert_link <path> <target>
assert_link() {
    if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; then
        pass "link $1"
    else
        fail "link $1 -> $2 (got: $(readlink "$1" 2>/dev/null || echo none))"
    fi
}

# Make a directory holding only the named tools, for tests that need a bare PATH.
# bare_path <dir> <tool>...
bare_path() {
    dir=$1
    shift
    mkdir -p "$dir"
    for tool in "$@"; do
        ln -sf "$(command -v "$tool")" "$dir/$tool"
    done
}

# proc_tree <pid>: print the pid and every process descended from it.
proc_tree() {
    ps -A -o pid= -o ppid= | awk -v root="$1" '
        { parent[$1] = $2 }
        END {
            want[root] = 1
            for (changed = 1; changed;) {
                changed = 0
                for (p in parent)
                    if (!(p in want) && (parent[p] in want)) { want[p] = 1; changed = 1 }
            }
            for (p in want) print p
        }'
}

# run_with_deadline <seconds> <command> [args...]: run the command; when it is still
# running after <seconds>, stop it and everything it started (TERM, then KILL 10 s
# later), say so on stderr and return 124. Otherwise return the command's status.
# The whole tree matters: a child left running (an Emacs daemon, a `sleep`) would keep
# a caller's $(...) open. No coreutils `timeout` needed; works in bash and dash.
run_with_deadline() {
    rwd_secs=$1
    shift
    "$@" &
    rwd_pid=$!
    rwd_flag=$(mktemp)
    (
        trap 'kill "$rwd_sleep" 2>/dev/null; exit 0' TERM
        sleep "$rwd_secs" &
        rwd_sleep=$!
        wait "$rwd_sleep"
        kill -0 "$rwd_pid" 2>/dev/null || exit 0
        echo timeout >"$rwd_flag"
        # Collect the tree first: children of a stopped parent move to init.
        rwd_pids=$(proc_tree "$rwd_pid")
        # shellcheck disable=SC2086 # a list of pids
        kill -TERM $rwd_pids 2>/dev/null
        rwd_i=0
        # shellcheck disable=SC2086
        while [ "$rwd_i" -lt 10 ] && kill -0 $rwd_pids 2>/dev/null; do
            sleep 1
            rwd_i=$((rwd_i + 1))
        done
        # shellcheck disable=SC2086
        kill -KILL $rwd_pids 2>/dev/null
    ) >/dev/null 2>&1 &
    rwd_watch=$!
    wait "$rwd_pid"
    rwd_status=$?
    kill -TERM "$rwd_watch" 2>/dev/null
    wait "$rwd_watch" 2>/dev/null
    if [ -s "$rwd_flag" ]; then
        rm -f "$rwd_flag"
        printf 'deadline: stopped after %ss: %s\n' "$rwd_secs" "$*" >&2
        return 124
    fi
    rm -f "$rwd_flag"
    return "$rwd_status"
}

done_testing() {
    [ "$failures" -eq 0 ] || exit 1
    exit 0
}
