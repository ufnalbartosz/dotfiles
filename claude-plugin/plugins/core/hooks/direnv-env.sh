#!/bin/sh
# SessionStart and CwdChanged hook: load the folder's direnv environment into Claude's
# shell commands. direnv's own zsh hook runs at a prompt, which Claude's shell never shows.
# Claude Code runs the lines written to CLAUDE_ENV_FILE before each command. An .envrc
# that is not allowed yet stays unloaded; run `direnv allow` there once.
cat >/dev/null
[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
command -v direnv >/dev/null 2>&1 || exit 0
vars=$(direnv export bash 2>/dev/null) || exit 0
[ -z "$vars" ] || printf '%s\n' "$vars" >>"$CLAUDE_ENV_FILE"
exit 0
