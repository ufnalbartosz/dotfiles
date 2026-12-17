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

done_testing() {
    [ "$failures" -eq 0 ] || exit 1
    exit 0
}
