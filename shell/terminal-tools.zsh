# Terminal search and preview tools.

# direnv: auto-activate the per-worktree .envrc (shared venv) on cd. Guarded so
# the shell still starts cleanly if direnv isn't installed yet.
if command -v direnv >/dev/null 2>&1; then eval "$(direnv hook zsh)"; fi

# zoxide: `z <part of a path>` jumps to a folder you use often, `zi` picks one with fzf.
# An alias would win over zoxide's function: drop the one Oh My Zsh's z plugin sets.
if command -v zoxide >/dev/null 2>&1; then
  unalias z zi 2>/dev/null
  eval "$(zoxide init zsh)"
fi

# Quick file search with preview using fzf and bat.
alias p="fzf --preview 'bat --color=always --style=numbers --line-range=:500 {}'"

# Interactive ripgrep: search text within files with a live preview. Enter opens the
# match in the Emacs of this cmux workspace (`e`), or in vim where `e` is not installed.
fif() {
  if [ "$#" -eq 0 ]; then
    echo "usage: fif <search phrase>" >&2
    return 2
  fi

  local query="$*" open='vim {1} +{2}'
  command -v e >/dev/null 2>&1 && open='E_FOCUS=1 e {1}:{2}'
  rg --column --line-number --no-heading --color=always --smart-case "$query" | fzf \
    --ansi \
    --color "hl:-1:underline,hl+:-1:underline:reverse" \
    --delimiter : \
    --preview 'bat --color=always --style=numbers --highlight-line {2} {1}' \
    --preview-window 'up,60%,border-bottom,+{2}+3/3' \
    --bind "enter:become($open)"
}
