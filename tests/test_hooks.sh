#!/bin/sh
# Tests for the core plugin hooks: precommit-gate and python-check.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
HOOKS="$REPO/claude-plugin/plugins/core/hooks"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo/sub"
git -C "$tmp/repo" init -q
git -C "$tmp/repo/sub" init -q
repo=$(cd "$tmp/repo" && pwd -P)

# gate <command>: run precommit-gate in dry-run mode from $repo, print what it says.
gate() {
    jq -n --arg c "$1" --arg d "$repo" '{tool_input: {command: $c}, cwd: $d}' |
        PRECOMMIT_GATE_DRY_RUN=1 bash "$HOOKS/precommit-gate.sh"
}

assert_eq "gate: $repo" "$(gate 'git commit -m x')" "plain git commit is gated"
assert_eq "gate: $repo/sub" "$(gate 'cd sub && git commit -m x')" "cd before commit moves the gate"
assert_eq "gate: $repo/sub" "$(gate "git -C $repo/sub commit")" "git -C picks the repo"
assert_eq "gate: $repo" "$(gate 'git --no-pager -c user.name=x commit -q')" "global options before commit"
mkdir -p "$tmp/repo/my dir"
git -C "$tmp/repo/my dir" init -q
assert_eq "gate: $repo/my dir" "$(gate 'cd "my dir" && git commit -m x')" "cd to a quoted path with a space"
assert_eq "gate: $repo/sub" "$(HOME="$repo/sub" gate 'cd ~ && git commit -m x')" "cd ~ moves the gate home"
assert_eq "gate: $repo/sub" "$(gate '(cd sub && git commit -m x)')" "cd inside a subshell"
assert_eq "gate: $repo" "$(gate 'cd nope; git commit -m x')" "a failed cd keeps the directory"
assert_eq "" "$(gate 'git log --grep commit')" "git log --grep commit is not a commit"
assert_eq "" "$(gate 'echo git commit')" "echo git commit is not a commit"
assert_eq "" "$(gate 'git commit-tree abc')" "commit-tree is not a commit"
assert_eq "" "$(gate 'grep -r "git commit" .')" "grep for the words is not a commit"

# The gate runs pytest when there is a tests/ folder. A stub pytest exits with $STUB_RC.
mkdir -p "$tmp/pytest-bin" "$tmp/shell-tests/tests"
git -C "$tmp/shell-tests" init -q
# shellcheck disable=SC2016 # a stub script, not shell to expand here
printf '#!/bin/sh\nexit "$STUB_RC"\n' >"$tmp/pytest-bin/pytest"
chmod +x "$tmp/pytest-bin/pytest"
# gate_code <pytest exit code>: print the gate's exit code for a commit in that repo.
gate_code() {
    jq -n --arg d "$tmp/shell-tests" '{tool_input: {command: "git commit -m x"}, cwd: $d}' |
        STUB_RC=$1 PATH="$tmp/pytest-bin:$PATH" bash "$HOOKS/precommit-gate.sh" >/dev/null 2>&1
    echo $?
}
assert_eq 0 "$(gate_code 0)" "passing tests let the commit through"
assert_eq 0 "$(gate_code 5)" "a tests/ folder without Python tests lets the commit through"
assert_eq 2 "$(gate_code 1)" "failing tests block the commit"

# python-check on a machine with no ruff, uv or uvx: nothing to run, never block.
bare_path "$tmp/bin" jq dirname cat head
printf 'def f(x: int) -> int:\n    return x\n' >"$tmp/ok.py"
out=$(jq -n --arg f "$tmp/ok.py" '{tool_input: {file_path: $f}}' |
    PATH="$tmp/bin" /bin/bash "$HOOKS/python-check.sh" 2>&1)
code=$?
assert_eq "0" "$code" "python-check exits 0 without ruff/uv"
assert_eq "" "$out" "python-check is silent without ruff/uv"

# --- direnv-env: the folder's direnv variables go to CLAUDE_ENV_FILE ---
mkdir -p "$tmp/direnv-bin"
# shellcheck disable=SC2016 # a stub script, not shell to expand here
printf '%s\n' '#!/bin/sh' '[ "$*" = "export bash" ] && [ -z "${BLOCKED:-}" ] || exit 1' 'echo "export FROM_ENVRC=1;"' >"$tmp/direnv-bin/direnv"
chmod +x "$tmp/direnv-bin/direnv"
envfile=$tmp/claude-env
echo 'export OTHER=1' >"$envfile"
echo '{}' | CLAUDE_ENV_FILE=$envfile PATH="$tmp/direnv-bin:$PATH" sh "$HOOKS/direnv-env.sh"
assert_eq "export OTHER=1
export FROM_ENVRC=1;" "$(cat "$envfile")" "direnv variables added, other hooks' lines kept"
echo '{}' | BLOCKED=1 CLAUDE_ENV_FILE=$envfile PATH="$tmp/direnv-bin:$PATH" sh "$HOOKS/direnv-env.sh"
assert_eq "0 2" "$? $(wc -l <"$envfile" | tr -d ' ')" "an .envrc that is not allowed changes nothing"

done_testing
