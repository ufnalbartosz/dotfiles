#!/bin/sh
# shellcheck disable=SC2016 # stub scripts and seeds are literal shell text
# Tests for install.sh: the default (agents) layer, --check, --no-plugin, settings merge.
# Every run uses a throwaway HOME whose path contains a space, and a stub `claude`.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset XDG_CONFIG_HOME DOTFILES_JSON ZSH ZSH_CUSTOM

mkdir -p "$tmp/stub"
cat >"$tmp/stub/claude" <<'EOF'
#!/bin/sh
# Stub Claude CLI: log every call; remember the marketplace and installs so the
# list commands report them the way the real CLI does.
echo "$*" >>"$STUB_LOG"
case "$1 $2 $3" in
    "plugin marketplace add") echo "$4" >"$STUB_LOG.market" ;;
    "plugin marketplace list") [ -f "$STUB_LOG.market" ] &&
        printf '[{"name": "dotfiles", "source": "directory", "path": "%s"}]\n' "$(cat "$STUB_LOG.market")" ||
        echo '[]' ;;
    "plugin install "*) echo "$3" >>"$STUB_LOG.installed" ;;
    "plugin list "*) cat "$STUB_LOG.installed" 2>/dev/null ;;
esac
exit 0
EOF
chmod +x "$tmp/stub/claude"
PATH="$tmp/stub:$PATH"

# fresh_home <name>: point HOME at a new empty dir (path with a space) and reset the stub log.
fresh_home() {
    HOME="$tmp/home $1"
    mkdir -p "$HOME"
    STUB_LOG="$tmp/claude-$1.log"
    export HOME STUB_LOG
}

install() { sh "$REPO/install.sh" "$@"; }

settings() { jq -c "$1" "$HOME/.claude/settings.json"; }

# --- fresh machine ---
fresh_home fresh
install >/dev/null 2>&1
assert_eq 0 $? "fresh install exits 0"
assert_link "$HOME/.claude/CLAUDE.md" "$REPO/AGENTS.md"
assert_link "$HOME/.claude/rules/python.md" "$REPO/claude/rules/python.md"
assert_link "$HOME/.config/worktrunk/config.toml" "$REPO/git/worktrunk.toml"
assert_link "$HOME/.vimrc" "$REPO/vim/vimrc"
assert_link "$HOME/.tmux.conf" "$REPO/tmux/tmux.conf"
log=$(cat "$STUB_LOG")
assert_contains "$log" "plugin marketplace add $REPO/claude-plugin" "registers the marketplace"
assert_contains "$log" "plugin install core@dotfiles" "installs core"
assert_contains "$log" "plugin install cmux@dotfiles" "installs cmux"
assert_eq 90 "$(settings .cleanupPeriodDays)" "cleanupPeriodDays merged"
assert_contains "$(git config --file "$HOME/.gitconfig" --get-all include.path)" "$REPO/git/gitconfig" "gitconfig include added"
assert_eq 1 "$(grep -c 'shell/init.zsh' "$HOME/.zshrc")" ".zshrc sources init.zsh"

# --- second run is a no-op and --check agrees ---
install >/dev/null 2>&1
assert_eq 1 "$(grep -c 'shell/init.zsh' "$HOME/.zshrc")" ".zshrc line not duplicated"
assert_eq 1 "$(git config --file "$HOME/.gitconfig" --get-all include.path | grep -c dotfiles)" "include not duplicated"
out=$(install --check 2>&1)
assert_eq 0 $? "--check exits 0 when in sync"

# --- drift: missing link, dangling link into the repo ---
rm "$HOME/.vimrc"
mkdir -p "$HOME/.claude/skills"
ln -s "$REPO/claude/skills/gone" "$HOME/.claude/skills/gone"
out=$(install --check 2>&1)
assert_eq 1 $? "--check exits 1 on drift"
assert_contains "$out" "would link $HOME/.vimrc" "--check names the missing link"
assert_contains "$out" "would remove dangling link $HOME/.claude/skills/gone" "--check names the dangling link"
if [ -L "$HOME/.claude/skills/gone" ]; then pass "--check changes nothing"; else fail "--check changes nothing"; fi
install >/dev/null 2>&1
if [ -L "$HOME/.claude/skills/gone" ]; then fail "dangling link removed"; else pass "dangling link removed"; fi
assert_link "$HOME/.vimrc" "$REPO/vim/vimrc"

# --- live settings written by Claude/cmux survive; legacy entries go ---
seed='{"model":"x","hooks":{"Stop":[{"hooks":[{"type":"command","command":"cmux-hook"}]},{"hooks":[{"type":"command","command":"\"$HOME/.claude/hooks/notify.sh\" done"}]}],"PostToolUse":[{"matcher":"Write|Edit","hooks":[{"type":"command","command":"\"$HOME/.claude/hooks/python-check.sh\""}]}]},"permissions":{"allow":["Bash(ls:*)","WebSearch"]},"mcpServers":{"ruff":{},"pytest":{}}}'
for tool in jq python3; do
    fresh_home "merge-$tool"
    mkdir -p "$HOME/.claude"
    printf '%s\n' "$seed" >"$HOME/.claude/settings.json"
    DOTFILES_JSON=$tool install >/dev/null 2>&1
    assert_eq '"x"' "$(settings .model)" "[$tool] model kept"
    assert_eq '["cmux-hook"]' "$(settings '[.hooks[][].hooks[].command]')" "[$tool] cmux hook kept, legacy hooks removed"
    assert_eq '["Bash(ls:*)","WebSearch","WebFetch"]' "$(settings .permissions.allow)" "[$tool] allow is the ordered union"
    assert_eq 'null' "$(settings .mcpServers)" "[$tool] dead mcpServers removed"
    assert_eq 'true' "$(settings '.enabledPlugins["core@dotfiles"]')" "[$tool] core plugin enabled"
done

# --- a real file at a link target is backed up, never lost ---
fresh_home backup
mkdir -p "$HOME/.claude"
echo "my own notes" >"$HOME/.claude/CLAUDE.md"
install >/dev/null 2>&1
assert_link "$HOME/.claude/CLAUDE.md" "$REPO/AGENTS.md"
assert_eq "my own notes" "$(cat "$HOME/.claude"/CLAUDE.md.bak-*)" "backup keeps the old content"

# --- old setup.sh lines in .zshrc are replaced by the one init.zsh line ---
fresh_home zshrc
printf '%s\n' 'export FOO=1' '' '# Dotfiles zsh keymap: Emacs line editing' \
    "[ -f \"$REPO/shell/zsh-keys.zsh\" ] && source \"$REPO/shell/zsh-keys.zsh\"" >"$HOME/.zshrc"
install >/dev/null 2>&1
assert_eq 0 "$(grep -c 'zsh-keys.zsh' "$HOME/.zshrc")" "old source line removed"
assert_eq 0 "$(grep -c '^# Dotfiles ' "$HOME/.zshrc")" "old comment removed"
assert_eq 1 "$(grep -c '^export FOO=1$' "$HOME/.zshrc")" "user lines kept"

# --- --no-plugin links skills and merges hooks with repo paths ---
fresh_home noplugin
install --no-plugin >/dev/null 2>&1
assert_link "$HOME/.claude/skills/karpathy-guidelines" "$REPO/claude-plugin/plugins/core/skills/karpathy-guidelines"
assert_link "$HOME/.claude/skills/link-sessions" "$REPO/claude-plugin/plugins/cmux/skills/link-sessions"
assert_contains "$(settings '[.hooks.PostToolUse[].hooks[].command]')" "$REPO/claude-plugin/plugins/core/hooks/python-check.sh" "python-check hook merged"
assert_eq 'null' "$(settings '.enabledPlugins["core@dotfiles"]')" "core plugin not enabled without the marketplace"
if [ -s "$STUB_LOG" ]; then fail "--no-plugin does not call claude"; else pass "--no-plugin does not call claude"; fi
install --no-plugin >/dev/null 2>&1
assert_eq 1 "$(settings '[.hooks.PostToolUse[].hooks[].command] | length')" "hook not duplicated on re-run"

# --- --editor: Emacs config and `e` linked, old package caches kept, servers installed ---
# Runs from a copy of the repo: keeping caches writes into <repo>/emacs.
cp -R "$REPO" "$tmp/repo"
copy=$(cd "$tmp/repo" && pwd -P)
fresh_home editor
mkdir -p "$HOME/.emacs.d/elpa/somepkg"
echo "(old)" >"$HOME/.emacs.d/init.el"
for tool in uv npm; do
    printf '#!/bin/sh\necho "%s $*" >>"$STUB_LOG"\n' "$tool" >"$tmp/stub/$tool"
    chmod +x "$tmp/stub/$tool"
done
sh "$copy/install.sh" --editor >/dev/null 2>&1
assert_link "$HOME/.emacs.d" "$copy/emacs"
assert_link "$HOME/.local/bin/e" "$copy/bin/e"
assert_eq "(old)" "$(cat "$HOME"/.emacs.d.bak-*/init.el)" "old ~/.emacs.d backed up"
if [ -d "$copy/emacs/elpa/somepkg" ]; then pass "installed packages carried over"; else fail "installed packages carried over"; fi
log=$(cat "$STUB_LOG")
command -v basedpyright-langserver >/dev/null 2>&1 ||
    assert_contains "$log" "uv tool install basedpyright" "installs basedpyright with uv"
command -v bash-language-server >/dev/null 2>&1 ||
    assert_contains "$log" "npm install -g bash-language-server" "installs bash-language-server with npm"
rm "$tmp/stub/uv" "$tmp/stub/npm"

# --- --cursor: keybindings linked into Cursor's user dir (a path with a space on macOS) ---
fresh_home cursor
install --cursor >/dev/null 2>&1
if [ "$(uname)" = Darwin ]; then cursor_dir="$HOME/Library/Application Support/Cursor/User"; else cursor_dir="$HOME/.config/Cursor/User"; fi
assert_link "$cursor_dir/keybindings.json" "$REPO/mac/cursor/keybindings.json"

# --- --mac: Homebrew bundle, links, sudoers rule never installed without a terminal ---
if [ "$(uname)" = Darwin ]; then
    fresh_home mac
    for tool in brew sudo; do
        printf '#!/bin/sh\necho "%s $*" >>"$STUB_LOG"\n' "$tool" >"$tmp/stub/$tool"
        chmod +x "$tmp/stub/$tool"
    done
    printf '#!/bin/sh\necho "brew $*" >>"$STUB_LOG"\n[ "$1 $2" != "bundle check" ]\n' >"$tmp/stub/brew"
    out=$(DOTFILES_SUDOERS="$tmp/no-such-sudoers" install --mac 2>&1 </dev/null)
    log=$(cat "$STUB_LOG")
    assert_contains "$log" "brew bundle --file $REPO/mac/Brewfile --no-upgrade" "brew bundle from mac/Brewfile"
    assert_link "$HOME/.local/bin/cmux-sleep-sync" "$REPO/mac/cmux/cmux-sleep-sync"
    assert_link "$HOME/.config/ghostty/config" "$REPO/mac/ghostty/config"
    assert_eq 0 "$(printf '%s\n' "$log" | grep -c '^sudo')" "sudo not run without a terminal"
    assert_contains "$out" "sudo install -m 0440" "prints the sudoers command instead"
    rm "$tmp/stub/brew" "$tmp/stub/sudo"
fi

# --- --no-plugin also merges the cmux plugin's keep-awake hooks ---
assert_contains "$(HOME="$tmp/home noplugin" jq -c '[.hooks.UserPromptSubmit[]?.hooks[].command]' "$tmp/home noplugin/.claude/settings.json")" \
    "$REPO/claude-plugin/plugins/cmux/hooks/keep-awake.sh" "keep-awake hook merged without the plugin"

# --- the zsh entry point loads the tools ---
if command -v zsh >/dev/null 2>&1; then
    assert_eq "fif" "$(zsh -fc "source '$REPO/shell/init.zsh'; whence -w fif | cut -d: -f1")" "init.zsh defines fif"
fi

done_testing
