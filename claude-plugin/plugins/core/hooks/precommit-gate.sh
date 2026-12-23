#!/bin/bash
# PreToolUse(Bash) gate: before `git commit`, lint staged Python and run the project's tests.
# Exit 2 blocks the commit and feeds stderr back to Claude; exit 0 lets it through.
# Projects with real git pre-commit hooks are still checked by git itself on top of this.
# PRECOMMIT_GATE_DRY_RUN=1 prints "gate: <repo root>" for a commit and checks nothing.

input=$(cat)
command=$(jq -r '.tool_input.command // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")

# commit_dir <command> <dir>: print the directory the first `git commit` in the command
# runs in, or nothing. A segment (split on && || ; | ( ) and newlines) is a commit only
# when its first word is `git`, then global options, then `commit`. `cd` segments move
# the dir (quoted paths and ~ included); a cd that fails leaves it where it was.
commit_dir() {
  local cmd=$1 dir=$2 seg i gdir rest target new
  local -a w
  cmd=${cmd//&&/$'\n'}
  cmd=${cmd//||/$'\n'}
  cmd=${cmd//;/$'\n'}
  cmd=${cmd//|/$'\n'}
  cmd=${cmd//[()]/$'\n'}
  while IFS= read -r seg; do
    read -r -a w <<<"$seg"
    i=0
    while [[ $i -lt ${#w[@]} && ${w[$i]} == [A-Za-z_]*=* ]]; do i=$((i + 1)); done
    [[ $i -lt ${#w[@]} ]] || continue
    case ${w[$i]} in
      cd)
        rest=${seg#*cd}
        rest=${rest#"${rest%%[![:space:]]*}"}
        case $rest in
          \"*) target=${rest#\"} target=${target%%\"*} ;;
          \'*) target=${rest#\'} target=${target%%\'*} ;;
          *) target=${rest%%[[:space:]]*} ;;
        esac
        [[ -n $target ]] || target=$HOME
        case $target in \~ | \~/*) target=$HOME${target#\~} ;; esac
        new=$(cd "$dir" 2>/dev/null && cd "$target" 2>/dev/null && pwd -P) && dir=$new
        continue
        ;;
      git) ;;
      *) continue ;;
    esac
    gdir=$dir
    i=$((i + 1))
    while [[ $i -lt ${#w[@]} ]]; do
      case ${w[$i]} in
        -C)
          i=$((i + 1))
          gdir=$(cd "$dir" 2>/dev/null && cd "${w[$i]//[\"\']/}" 2>/dev/null && pwd -P) || return 0
          ;;
        -c) i=$((i + 1)) ;;
        -p | -P | --paginate | --no-pager | --bare | --literal-pathspecs | --no-replace-objects | --git-dir=* | --work-tree=* | --namespace=*) ;;
        commit)
          echo "$gdir"
          return 0
          ;;
        *) break ;;
      esac
      i=$((i + 1))
    done
  done <<<"$cmd"
}

dir=$(commit_dir "$command" "${cwd:-$PWD}")
[ -n "$dir" ] || exit 0
root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root" || exit 0

if [ -n "${PRECOMMIT_GATE_DRY_RUN:-}" ]; then
  echo "gate: $root"
  exit 0
fi

fail() {
  echo "pre-commit gate: $1 — fix before committing." >&2
  tail -40 <<<"$2" >&2
  exit 2
}

# Lint staged Python files.
if command -v ruff >/dev/null 2>&1 && git diff --cached --name-only --diff-filter=ACM -z -- '*.py' | grep -qz .; then
  out=$(git diff --cached --name-only --diff-filter=ACM -z -- '*.py' | xargs -0 ruff check 2>&1) \
    || fail "ruff check failed" "$out"
fi

# run_pytest <command...>: run it; block the commit when tests fail. Exit code 5 means
# pytest collected no tests (a tests/ folder of shell or JS tests): let the commit through.
run_pytest() {
  local rc=0
  out=$("$@" 2>&1) || rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 5 ] || fail "pytest failed" "$out"
}

# Run the project's tests.
# Opt-out for repos whose tests are red by design (e.g. exercise templates).
[ -f .claude/allow-red-tests ] && exit 0
if [ -f package.json ] && jq -e '.scripts.test and (.scripts.test | contains("no test specified") | not)' package.json >/dev/null 2>&1; then
  out=$(npm test --silent 2>&1) || fail "npm test failed" "$out"
elif [ -f pytest.ini ] || [ -f conftest.py ] || [ -d tests ] || grep -qs '\[tool\.pytest' pyproject.toml; then
  # Prefer the project's own environment (uv), then a global pytest.
  if [ -f pyproject.toml ] && command -v uv >/dev/null 2>&1 && uv run --quiet python -c 'import pytest' >/dev/null 2>&1; then
    run_pytest uv run --quiet python -m pytest -x -q
  elif command -v pytest >/dev/null 2>&1; then
    run_pytest pytest -x -q
  elif python3 -c 'import pytest' >/dev/null 2>&1; then
    run_pytest python3 -m pytest -x -q
  fi
fi

exit 0
