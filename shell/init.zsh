# Entry point for the repo's zsh setup. install.sh adds one line to ~/.zshrc that sources it.
# DOTFILES is the repo root, found from this file's own path.
typeset -g DOTFILES=${${(%):-%x}:A:h:h}

# ~/.local/bin holds the linked tools (e, cmux-sleep-sync).
[[ :$PATH: == *:$HOME/.local/bin:* ]] || PATH="$HOME/.local/bin:$PATH"

source "$DOTFILES/shell/terminal-tools.zsh"
[[ $OSTYPE == darwin* && -f $DOTFILES/mac/sleep/macos-sleep.zsh ]] && source "$DOTFILES/mac/sleep/macos-sleep.zsh"

# Last: pins the Emacs keymap after anything that might switch it.
source "$DOTFILES/shell/zsh-keys.zsh"
