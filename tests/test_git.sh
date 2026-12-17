#!/bin/sh
# Tests for git/gitconfig: delta pages and filters diffs when installed; without it
# git falls back to less and cat instead of failing.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
for tool in less cat; do ln -s "$(command -v "$tool")" "$tmp/bin/$tool"; done
pager=$(git config --file "$REPO/git/gitconfig" core.pager)
filter=$(git config --file "$REPO/git/gitconfig" interactive.diffFilter)

# run_git_cmd <command>: run a git pager/filter command the way git does, on "hello".
run_git_cmd() { printf 'hello\n' | PATH="$tmp/bin" /bin/sh -c "$1" 2>&1; }

assert_eq "hello" "$(run_git_cmd "$pager")" "no delta: the pager falls back to less"
assert_eq "hello" "$(run_git_cmd "$filter")" "no delta: the diff filter falls back to cat"

printf '#!/bin/sh\ncat >/dev/null\necho "delta $*"\n' >"$tmp/bin/delta"
chmod +x "$tmp/bin/delta"
assert_eq "delta " "$(run_git_cmd "$pager")" "with delta: delta pages"
assert_eq "delta --color-only" "$(run_git_cmd "$filter")" "with delta: delta filters diffs"

done_testing
