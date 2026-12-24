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
if [ -n "${STUB_REFUSE:-}" ]; then
    case "$1 $2 $3" in "plugin marketplace add" | "plugin install "*) exit 1 ;; esac
fi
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
assert_eq 1 "$(git config --file "$HOME/.gitconfig" --get-all include.path | grep -Fxc "$REPO/git/gitconfig")" "include not duplicated"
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
assert_link "$HOME/.claude/skills/dotfiles" "$REPO/claude-plugin/plugins/core/skills/dotfiles"
assert_contains "$(settings '[.hooks.PostToolUse[].hooks[].command]')" "$REPO/claude-plugin/plugins/core/hooks/python-check.sh" "python-check hook merged"
assert_eq 'null' "$(settings '.enabledPlugins["core@dotfiles"]')" "core plugin not enabled without the marketplace"
if [ -s "$STUB_LOG" ]; then fail "--no-plugin does not call claude"; else pass "--no-plugin does not call claude"; fi
install --no-plugin >/dev/null 2>&1
assert_eq 1 "$(settings '[.hooks.PostToolUse[].hooks[].command] | length')" "hook not duplicated on re-run"

# --- --editor: Emacs config and `e` linked, old package caches kept, servers installed ---
# Runs from a copy of the repo: keeping caches writes into <repo>/emacs.
# The checkout may hold its own (git-ignored) caches after a real install: drop them.
cp -R "$REPO" "$tmp/repo"
rm -rf "$tmp/repo/emacs/elpa" "$tmp/repo/emacs/eln-cache" "$tmp/repo/emacs/tree-sitter"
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
assert_link "$HOME/.local/bin/cmux-preview" "$copy/bin/cmux-preview"
assert_eq "(old)" "$(cat "$HOME"/.emacs.d.bak-*/init.el)" "old ~/.emacs.d backed up"
if [ -d "$copy/emacs/elpa/somepkg" ]; then pass "installed packages carried over"; else fail "installed packages carried over"; fi
log=$(cat "$STUB_LOG")
command -v ty >/dev/null 2>&1 ||
    assert_contains "$log" "uv tool install ty" "installs ty with uv"
command -v bash-language-server >/dev/null 2>&1 ||
    assert_contains "$log" "npm install -g bash-language-server" "installs bash-language-server with npm"
command -v typescript-language-server >/dev/null 2>&1 ||
    assert_contains "$log" "npm install -g typescript-language-server typescript@6" "installs TypeScript 6, which has tsserver"
if [ "$(uname)" = Darwin ] && command -v osacompile >/dev/null 2>&1; then
    app="$HOME/Applications/Emacsmux.app"
    assert_eq com.ufnalbartosz.emacsmux \
        "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)" \
        "builds Emacsmux.app"
    assert_eq true "$(/usr/libexec/PlistBuddy -c 'Print :LSUIElement' "$app/Contents/Info.plist" 2>/dev/null)" \
        "Emacsmux.app shows no Dock icon"
    if codesign -v "$app" 2>/dev/null; then pass "Emacsmux.app signature is valid"; else fail "Emacsmux.app signature is valid"; fi
    out=$(sh "$copy/install.sh" --editor --check 2>&1)
    assert_eq 0 "$(printf '%s\n' "$out" | grep -c 'Emacsmux')" "an unchanged app is not rebuilt"
    old="$HOME/Applications/Emacs in cmux.app"
    mkdir -p "$old/Contents"
    /usr/libexec/PlistBuddy -c 'Add :CFBundleIdentifier string com.ufnalbartosz.emacs-in-cmux' "$old/Contents/Info.plist" >/dev/null
    other="$HOME/Applications/Other.app"
    mkdir -p "$other/Contents"
    sh "$copy/install.sh" --editor >/dev/null 2>&1
    if [ -e "$old" ]; then fail "the old Emacs in cmux.app build is removed"; else pass "the old Emacs in cmux.app build is removed"; fi
    if [ -d "$other" ]; then pass "other apps stay"; else fail "other apps stay"; fi
    echo "-- changed" >>"$copy/mac/emacsmux/main.applescript"
    out=$(sh "$copy/install.sh" --editor --check 2>&1)
    assert_contains "$out" "would build $app" "a changed source rebuilds the app"
fi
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
    printf '#!/bin/sh\necho "brew $*" >>"$STUB_LOG"\n[ "$1" = bundle ] && cat "$3" >>"$STUB_LOG.brewfile"\nexit 0\n' >"$tmp/stub/brew"
    printf '%s\n' 'brew "git"            # git: present on every test machine' \
        'brew "nosuch-tool-x"  # nosuch-tool-x: never installed' \
        'cask "nosuch-app"     # /Applications/Nosuch Test.app: an app path' >"$tmp/Brewfile"
    out=$(DOTFILES_BREWFILE="$tmp/Brewfile" install --mac --check 2>&1 </dev/null)
    assert_contains "$out" "would brew install nosuch-tool-x nosuch-app" "--check names only the missing Homebrew entries"
    out=$(DOTFILES_BREWFILE="$tmp/Brewfile" DOTFILES_SUDOERS="$tmp/no-such-sudoers" install --mac 2>&1 </dev/null)
    log=$(cat "$STUB_LOG")
    assert_contains "$log" "brew bundle --file" "brew bundle runs for missing entries"
    assert_eq 'brew "nosuch-tool-x"
cask "nosuch-app"' "$(cat "$STUB_LOG.brewfile")" "the bundle holds only entries whose command or app is missing"
    assert_link "$HOME/.local/bin/cmux-sleep-sync" "$REPO/mac/cmux/cmux-sleep-sync"
    assert_link "$HOME/.local/bin/cmux-login-heal" "$REPO/mac/cmux/cmux-login-heal"
    agent=com.ufnalbartosz.cmux-login-heal.plist
    assert_link "$HOME/Library/LaunchAgents/$agent" "$REPO/mac/cmux/$agent"
    if plutil -lint "$REPO/mac/cmux/$agent" >/dev/null; then pass "the login agent is a valid plist"; else fail "the login agent is a valid plist"; fi
    assert_link "$HOME/.config/ghostty/config" "$REPO/mac/ghostty/config"
    assert_eq 0 "$(printf '%s\n' "$log" | grep -c '^sudo')" "sudo not run without a terminal"
    assert_contains "$out" "sudo install -m 0440" "prints the sudoers command instead"
    rm "$tmp/stub/brew" "$tmp/stub/sudo"
fi

# --- --no-plugin also merges the cmux plugin's keep-awake hooks ---
assert_contains "$(HOME="$tmp/home noplugin" jq -c '[.hooks.UserPromptSubmit[]?.hooks[].command]' "$tmp/home noplugin/.claude/settings.json")" \
    "$REPO/claude-plugin/plugins/cmux/hooks/keep-awake.sh" "keep-awake hook merged without the plugin"

# --- plugins refused (policy, or claude missing): skills and hooks fall back to links ---
fresh_home refused
out=$(STUB_REFUSE=1 install 2>&1)
assert_link "$HOME/.claude/skills/karpathy-guidelines" "$REPO/claude-plugin/plugins/core/skills/karpathy-guidelines"
assert_contains "$(settings '[.hooks.PostToolUse[].hooks[].command]')" "$REPO/claude-plugin/plugins/core/hooks/python-check.sh" "hooks merged when plugins are refused"
assert_eq 'null' "$(settings '.enabledPlugins["core@dotfiles"]')" "refused plugins are not enabled"
assert_contains "$out" "plugins unavailable" "says the plugins could not be installed"
assert_eq 0 "$(printf '%s\n' "$out" | grep -c 'installed and refreshed')" "no false success message"
fresh_home noclaude
PATH="$(dirname "$(command -v jq)"):/usr/bin:/bin" sh "$REPO/install.sh" >/dev/null 2>&1
assert_link "$HOME/.claude/skills/dotfiles" "$REPO/claude-plugin/plugins/core/skills/dotfiles"

# --- a plain re-run keeps the layers of the last run ---
HOME="$tmp/home cursor"
STUB_LOG="$tmp/claude-cursor.log"
rm "$cursor_dir/keybindings.json"
out=$(install --check 2>&1)
assert_contains "$out" "would link $cursor_dir/keybindings.json" "--check without flags checks the layers installed last"
HOME="$tmp/home noplugin"
STUB_LOG="$tmp/claude-noplugin.log"
install >/dev/null 2>&1
assert_link "$HOME/.claude/skills/karpathy-guidelines" "$REPO/claude-plugin/plugins/core/skills/karpathy-guidelines"
if [ -s "$STUB_LOG" ]; then fail "plain re-run of a --no-plugin machine stays without the plugin"; else pass "plain re-run of a --no-plugin machine stays without the plugin"; fi

# --- plugin mode: a real skill dir the plugin now provides is moved aside, not loaded twice ---
fresh_home realskill
mkdir -p "$HOME/.claude/skills/karpathy-guidelines" "$HOME/.claude/skills/mine"
echo "old copy" >"$HOME/.claude/skills/karpathy-guidelines/SKILL.md"
install >/dev/null 2>&1
if [ -e "$HOME/.claude/skills/karpathy-guidelines" ]; then fail "plugin skill dir moved out of skills"; else pass "plugin skill dir moved out of skills"; fi
assert_eq "old copy" "$(cat "$HOME/.claude/backups/skills"/karpathy-guidelines.bak-*/SKILL.md)" "moved to ~/.claude/backups/skills"
if [ -d "$HOME/.claude/skills/mine" ]; then pass "other skills left alone"; else fail "other skills left alone"; fi

# --- only the hooks earlier versions of this repo wrote are removed ---
fresh_home ownhook
mkdir -p "$HOME/.claude"
printf '%s\n' '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"\"$HOME/.claude/hooks/my-own-thing.sh\""},{"type":"command","command":"\"$HOME/.claude/hooks/notify.sh\" done"}]}]}}' >"$HOME/.claude/settings.json"
for tool in jq python3; do
    cp "$HOME/.claude/settings.json" "$tmp/ownhook-seed.json"
    DOTFILES_JSON=$tool install >/dev/null 2>&1
    assert_eq '["\"$HOME/.claude/hooks/my-own-thing.sh\""]' "$(settings '[.hooks.Stop[].hooks[].command]')" "[$tool] user hook in ~/.claude/hooks kept"
    cp "$tmp/ownhook-seed.json" "$HOME/.claude/settings.json"
done

# --- --check names settings keys, never prints their values ---
fresh_home secret
mkdir -p "$HOME/.claude"
# apiToken sorts last among the live keys, so the merge adds a comma to its line.
printf '%s\n' '{"apiToken":"tok-12345"}' >"$HOME/.claude/settings.json"
out=$(install --check 2>&1)
assert_eq 0 "$(printf '%s\n' "$out" | grep -c 'tok-12345')" "--check output has no settings values"
assert_contains "$out" "cleanupPeriodDays" "--check names the keys that would change"

# --- Oh My Zsh: plugins for tools the machine lacks are left out ---
fresh_home omz
mkdir -p "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"
# shellcheck disable=SC2016 # zsh code for ~/.zshrc, not shell to expand here
printf '%s\n' 'export ZSH="$HOME/.oh-my-zsh"' 'plugins=(git)' 'source $ZSH/oh-my-zsh.sh' 'export AFTER=1' >"$HOME/.zshrc"
echo 'alias omz_alias=true' >"$HOME/.oh-my-zsh/oh-my-zsh.sh"
# A PATH of the system tools minus fzf and gh, which CI runners have in /usr/bin.
mkdir -p "$tmp/nofzf"
for dir in "$(dirname "$(command -v jq)")" /usr/bin /bin; do
    for tool in "$dir"/*; do
        name=${tool##*/}
        case $name in fzf | gh) continue ;; esac
        [ -e "$tmp/nofzf/$name" ] || ln -s "$tool" "$tmp/nofzf/$name"
    done
done
PATH="$tmp/stub:$tmp/nofzf" sh "$REPO/install.sh" >/dev/null 2>&1
line=$(grep '^plugins=' "$HOME/.zshrc")
case $line in *" fzf "* | *" gh "*) fail "no fzf or gh plugin without fzf and gh: $line" ;; *) pass "no fzf or gh plugin without fzf and gh" ;; esac
assert_contains "$line" "zsh-autosuggestions zsh-syntax-highlighting)" "syntax highlighting stays last"

# --- Oh My Zsh loads for a person, not for an agent's non-interactive shell ---
# shellcheck disable=SC2016 # the line as it stands in ~/.zshrc
guarded='[[ -o interactive ]] && source $ZSH/oh-my-zsh.sh'
assert_eq 1 "$(grep -Fxc "$guarded" "$HOME/.zshrc")" "Oh My Zsh line is guarded"
PATH="$tmp/stub:$tmp/nofzf" sh "$REPO/install.sh" >/dev/null 2>&1
assert_eq 1 "$(grep -Fxc "$guarded" "$HOME/.zshrc")" "guard not added twice"
if command -v zsh >/dev/null 2>&1; then
    # shellcheck disable=SC2016 # zsh code
    probe='source "$HOME/.zshrc" 2>/dev/null; print "$+aliases[omz_alias] $AFTER $+functions[fif]"'
    assert_eq "0 1 1" "$(zsh -fc "$probe")" "agent shell: exports and init.zsh, no Oh My Zsh"
    assert_eq "1 1 1" "$(zsh -fic "$probe" 2>/dev/null)" "interactive shell: Oh My Zsh too"
fi

# --- the zsh entry point loads the tools ---
if command -v zsh >/dev/null 2>&1; then
    assert_eq "fif" "$(zsh -fc "source '$REPO/shell/init.zsh'; whence -w fif | cut -d: -f1")" "init.zsh defines fif"
fi

done_testing
