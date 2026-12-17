#!/bin/sh
# Set up this dotfiles repo on the current machine. Safe to re-run.
#
# Default layer (any OS, needs sh, git, and jq or python3): Claude Code harness
# (instructions, rules, owned settings keys, the dotfiles plugin marketplace),
# zsh entry point, git include, worktrunk/tmux/vim config.
# Optional layers: --editor, --mac, --cursor (--all = all three).
# --check changes nothing: it prints one "would ..." line per change and exits 1
# when anything would change.
set -u

DOTFILES=$(cd "$(dirname "$0")" && pwd -P)
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
STAMP=$(date +%Y%m%d-%H%M%S)
CHECK=0
NO_PLUGIN=0
WANT_EDITOR=0
WANT_MAC=0
WANT_CURSOR=0
DRIFT=0
PLANNED=""

usage() {
    cat <<'EOF'
Usage: install.sh [options]

  (no options)  Claude Code harness, zsh, git, worktrunk, tmux, vim
  --editor      Emacs config, the `e` opener, language servers
  --mac         Homebrew bundle, cmux, Ghostty, keep-awake sudoers rule
  --cursor      Cursor keybindings
  --all         all of the above
  --no-plugin   link skills and hooks directly instead of using the plugin
                marketplace (machines that block plugins)
  --check       change nothing; list what would change; exit 1 if anything would
  -h, --help    this help
EOF
}

for arg in "$@"; do
    case $arg in
        --editor) WANT_EDITOR=1 ;;
        --mac) WANT_MAC=1 ;;
        --cursor) WANT_CURSOR=1 ;;
        --all) WANT_EDITOR=1 WANT_MAC=1 WANT_CURSOR=1 ;;
        --no-plugin) NO_PLUGIN=1 ;;
        --check) CHECK=1 ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "install.sh: unknown option: $arg" >&2
            usage >&2
            exit 2
            ;;
    esac
done

# ---------------------------------------------------------------- helpers

say() { [ "$CHECK" = 1 ] || printf '  %s\n' "$*"; }
note() { printf '  note: %s\n' "$*"; }
has() { command -v "$1" >/dev/null 2>&1; }

# change <description>: --check reports it and returns 1 (caller skips the action);
# otherwise prints it and returns 0 (caller acts).
change() {
    if [ "$CHECK" = 1 ]; then
        printf 'would %s\n' "$*"
        DRIFT=1
        return 1
    fi
    say "$*"
    return 0
}

# backup <path>: move a real file or dir aside with a timestamp. Anything under
# ~/.claude/skills goes to ~/.claude/backups/skills, where Claude does not load it.
backup() {
    case $1 in
        "$HOME/.claude/skills/"*)
            mkdir -p "$HOME/.claude/backups/skills"
            backup_to="$HOME/.claude/backups/skills/$(basename "$1").bak-$STAMP"
            ;;
        *) backup_to="$1.bak-$STAMP" ;;
    esac
    mv "$1" "$backup_to"
    say "backed up $1 -> $backup_to"
}

# link <src> <dest>: make dest a symlink to src. Replaces an existing symlink;
# moves a real file or dir aside first. Never writes through a link.
link() {
    PLANNED="$PLANNED
$2"
    [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ] && return 0
    change "link $2 -> $1" || return 0
    mkdir -p "$(dirname "$2")"
    if [ -e "$2" ] && [ ! -L "$2" ]; then backup "$2"; fi
    ln -sfn "$1" "$2"
}

# prune_links <dir>...: remove symlinks into this repo whose target is gone.
prune_links() {
    for prune_dir in "$@"; do
        [ -d "$prune_dir" ] || continue
        for entry in "$prune_dir"/* "$prune_dir"/.[!.]*; do
            [ -L "$entry" ] || continue
            [ -e "$entry" ] && continue
            case $(readlink "$entry") in "$DOTFILES"/*) ;; *) continue ;; esac
            case $PLANNED in *"
$entry"*) continue ;; esac
            change "remove dangling link $entry" || continue
            rm "$entry"
        done
    done
}

json_tool() {
    case ${DOTFILES_JSON:-} in jq | python3)
        echo "$DOTFILES_JSON"
        return
        ;;
    esac
    if has jq; then echo jq; elif has python3; then echo python3; else echo none; fi
}

# merge_settings <tool> <live> <repo> <plugin|noplugin> <plugins dir>
# Print the live settings with the repo's owned keys merged in: objects merge with
# the repo winning, permissions.allow is the ordered union, legacy hook entries and
# dead MCP servers are removed. noplugin also adds the core and cmux plugin hooks
# with repo paths.
merge_settings() {
    if [ "$1" = jq ]; then
        jq --slurpfile repo "$3" --slurpfile core "$5/core/hooks/hooks.json" \
            --slurpfile cmux "$5/cmux/hooks/hooks.json" \
            --arg mode "$4" --arg plugins "$5" "$JQ_MERGE" "$2"
    else
        python3 -c "$PY_MERGE" "$2" "$3" "$4" "$5"
    fi
}

# shellcheck disable=SC2016 # a jq program, not shell
JQ_MERGE='
def uniq: reduce .[] as $x ([]; if any(.[]; . == $x) then . else . + [$x] end);
def legacy: (.command // "") as $c
  | ($c | contains("/.claude/hooks/"))
    or ($mode == "plugin" and ($c | contains("/claude-plugin/plugins/")));
($repo[0] | del(.hooks)
  | if $mode == "noplugin" then del(.enabledPlugins["core@dotfiles"], .enabledPlugins["cmux@dotfiles"]) else . end) as $r
| . as $live
| ($live * $r)
| .permissions.allow = ((($live.permissions.allow // []) + ($r.permissions.allow // [])) | uniq)
| if (.hooks | type) == "object" then
    .hooks |= (with_entries(.value |= (map(.hooks |= map(select(legacy | not)))
                                       | map(select((.hooks | length) > 0))))
               | with_entries(select((.value | length) > 0)))
  else . end
| if $mode == "noplugin" then
    del(.enabledPlugins["core@dotfiles"], .enabledPlugins["cmux@dotfiles"])
    | reduce ([["core", $core[0]], ["cmux", $cmux[0]]][] as [$name, $file]
              | ($plugins + "/" + $name) as $root
              | $file.hooks
              | walk(if type == "string" then gsub("\\$\\{CLAUDE_PLUGIN_ROOT\\}"; $root) else . end)
              | to_entries[]) as $e (.;
        reduce $e.value[] as $g (.;
          if any(.hooks[$e.key][]?.hooks[]?; .command == $g.hooks[0].command) then .
          else .hooks[$e.key] += [$g] end))
  else . end
| if .hooks == {} then del(.hooks) else . end
| if (.mcpServers | type) == "object" then
    del(.mcpServers.ruff, .mcpServers.pytest)
    | if .mcpServers == {} then del(.mcpServers) else . end
  else . end
| if .enabledPlugins == {} then del(.enabledPlugins) else . end
'

# shellcheck disable=SC2016 # a Python program, not shell
PY_MERGE='
import json, sys

live_path, repo_path, mode, plugins = sys.argv[1:5]
OURS = ("core@dotfiles", "cmux@dotfiles")


def load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def merge(a, b):
    if isinstance(a, dict) and isinstance(b, dict):
        out = dict(a)
        for k, v in b.items():
            out[k] = merge(a[k], v) if k in a else v
        return out
    return b


def legacy(cmd):
    return "/.claude/hooks/" in cmd or (
        mode == "plugin" and "/claude-plugin/plugins/" in cmd
    )


live = load(live_path)
repo = load(repo_path)
repo.pop("hooks", None)
if mode == "noplugin":
    for k in OURS:
        repo.get("enabledPlugins", {}).pop(k, None)
out = merge(live, repo)
allow = []
for x in live.get("permissions", {}).get("allow", []) + repo.get("permissions", {}).get("allow", []):
    if x not in allow:
        allow.append(x)
out.setdefault("permissions", {})["allow"] = allow
hooks = out.get("hooks")
if isinstance(hooks, dict):
    for event in list(hooks):
        groups = []
        for group in hooks[event]:
            group = dict(group)
            group["hooks"] = [h for h in group.get("hooks", []) if not legacy(h.get("command", ""))]
            if group["hooks"]:
                groups.append(group)
        if groups:
            hooks[event] = groups
        else:
            del hooks[event]
if mode == "noplugin":
    for k in OURS:
        out.get("enabledPlugins", {}).pop(k, None)
    add = []
    for name in ("core", "cmux"):
        root = plugins + "/" + name
        with open(root + "/hooks/hooks.json") as f:
            add.extend(json.loads(f.read().replace("${CLAUDE_PLUGIN_ROOT}", root))["hooks"].items())
    hooks = out.setdefault("hooks", {})
    for event, groups in add:
        for group in groups:
            cmd = group["hooks"][0]["command"]
            present = any(
                h.get("command") == cmd for g in hooks.get(event, []) for h in g.get("hooks", [])
            )
            if not present:
                hooks.setdefault(event, []).append(group)
if out.get("hooks") == {}:
    del out["hooks"]
mcp = out.get("mcpServers")
if isinstance(mcp, dict):
    mcp.pop("ruff", None)
    mcp.pop("pytest", None)
    if not mcp:
        del out["mcpServers"]
if out.get("enabledPlugins") == {}:
    del out["enabledPlugins"]
json.dump(out, sys.stdout, indent=2, ensure_ascii=False)
sys.stdout.write("\n")
'

# canonical <tool> <file>: print the JSON with sorted keys, for comparisons.
canonical() {
    if [ "$1" = jq ]; then
        jq -S . "$2"
    else
        python3 -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1])), indent=2, sort_keys=True))' "$2"
    fi
}

# marketplace_path: where Claude Code reads the `dotfiles` marketplace from, or nothing.
marketplace_path() {
    case $(json_tool) in
        jq) claude plugin marketplace list --json 2>/dev/null |
            jq -r '.[] | select(.name == "dotfiles") | .path // empty' 2>/dev/null ;;
        python3) claude plugin marketplace list --json 2>/dev/null | python3 -c '
import json, sys
try:
    items = json.load(sys.stdin)
except ValueError:
    items = []
print(next((m.get("path", "") for m in items if m.get("name") == "dotfiles"), ""))' ;;
    esac
}

# ---------------------------------------------------------------- agents layer

claude_settings() {
    live=$HOME/.claude/settings.json
    tool=$(json_tool)
    if [ "$tool" = none ]; then
        note "neither jq nor python3 found: $live not merged"
        return 0
    fi
    mode=plugin
    [ "$NO_PLUGIN" = 1 ] && mode=noplugin
    work=$(mktemp -d)
    [ -f "$live" ] || echo '{}' >"$work/live.json"
    [ -f "$live" ] && cp "$live" "$work/live.json"
    if ! merge_settings "$tool" "$work/live.json" "$DOTFILES/claude/settings.json" "$mode" \
        "$DOTFILES/claude-plugin/plugins" >"$work/merged.json"; then
        note "could not merge $live (invalid JSON?); left unchanged"
        rm -rf "$work"
        return 0
    fi
    canonical "$tool" "$work/live.json" >"$work/a"
    canonical "$tool" "$work/merged.json" >"$work/b"
    if [ ! -f "$live" ] || ! cmp -s "$work/a" "$work/b"; then
        if change "merge owned keys into $live"; then
            mkdir -p "$HOME/.claude/backups"
            [ -f "$live" ] && cp "$live" "$HOME/.claude/backups/settings.json.bak-$STAMP"
            [ -L "$live" ] && rm "$live"
            cat "$work/merged.json" >"$live"
        else
            diff "$work/a" "$work/b" | sed -n '1,20p' | sed 's/^/    /'
        fi
    fi
    rm -rf "$work"
}

claude_plugins() {
    if [ "$NO_PLUGIN" = 1 ]; then
        for skill in "$DOTFILES"/claude-plugin/plugins/*/skills/*/; do
            skill=${skill%/}
            link "$skill" "$HOME/.claude/skills/$(basename "$skill")"
        done
        return 0
    fi
    # The plugin provides these skills; links from an earlier --no-plugin run would load them twice.
    for entry in "$HOME/.claude/skills"/*; do
        [ -L "$entry" ] || continue
        case $(readlink "$entry") in
            "$DOTFILES"/claude-plugin/*) change "remove skill link $entry (the plugin provides it)" && rm "$entry" ;;
        esac
    done
    if ! has claude; then
        note "claude not found: plugins not registered (install Claude Code, then re-run)"
        return 0
    fi
    market="$DOTFILES/claude-plugin"
    current=$(marketplace_path)
    if [ "$CHECK" = 1 ]; then
        [ "$current" = "$market" ] || change "register plugin marketplace $market"
        list=$(claude plugin list 2>/dev/null)
        for plugin in core cmux; do
            case $list in *"$plugin@dotfiles"*) ;; *) change "install plugin $plugin@dotfiles" ;; esac
        done
        return 0
    fi
    if [ -n "$current" ] && [ "$current" != "$market" ]; then
        say "marketplace moved from $current; re-registering"
        claude plugin marketplace remove dotfiles >/dev/null 2>&1
    fi
    claude plugin marketplace add "$market" >/dev/null 2>&1 || note "could not register $market"
    for plugin in core cmux; do
        claude plugin install "$plugin@dotfiles" >/dev/null 2>&1 || note "could not install $plugin@dotfiles"
        claude plugin update "$plugin@dotfiles" >/dev/null 2>&1
    done
    say "plugins core@dotfiles, cmux@dotfiles installed and refreshed"
}

zshrc() {
    rc=$HOME/.zshrc
    line="[ -f \"$DOTFILES/shell/init.zsh\" ] && source \"$DOTFILES/shell/init.zsh\""
    want=$(mktemp)
    # Drop the per-file source lines (and their comments) that the old setup.sh added.
    if [ -f "$rc" ]; then
        awk -v d="$DOTFILES/shell/" -v line="$line" '
            index($0, "# Dotfiles ") == 1 { next }
            $0 != line && index($0, d) && index($0, "source") { next }
            { print }
            $0 == line { found = 1 }
            END { if (!found) { print ""; print "# dotfiles: zsh setup (added by install.sh)"; print line } }
        ' "$rc" >"$want"
    else
        printf '%s\n%s\n' "# dotfiles: zsh setup (added by install.sh)" "$line" >"$want"
    fi
    if ! cmp -s "$rc" "$want" 2>/dev/null; then
        if change "update $rc to source shell/init.zsh"; then
            [ -f "$rc" ] && cp "$rc" "$rc.bak-$STAMP"
            cat "$want" >"$rc"
        fi
    fi
    rm -f "$want"
}

ohmyzsh() {
    omz=${ZSH:-$HOME/.oh-my-zsh}
    [ -d "$omz" ] || return 0
    custom=${ZSH_CUSTOM:-$omz/custom}
    for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
        [ -d "$custom/plugins/$plugin" ] && continue
        change "clone $plugin into $custom/plugins" || continue
        git clone --quiet --depth 1 "https://github.com/zsh-users/$plugin" "$custom/plugins/$plugin"
    done
    # Only the stock `plugins=(git)` line is replaced; a customised list is left alone.
    # zsh-syntax-highlighting must stay last.
    plugins="git fzf z sudo extract gh macos copypath colored-man-pages zsh-autosuggestions zsh-syntax-highlighting"
    if grep -Eq '^plugins=\(git\)[[:space:]]*$' "$HOME/.zshrc" 2>/dev/null; then
        if change "set plugins=($plugins) in ~/.zshrc"; then
            tmp=$(mktemp)
            sed -E "s/^plugins=\(git\)[[:space:]]*$/plugins=($plugins)/" "$HOME/.zshrc" >"$tmp"
            cat "$tmp" >"$HOME/.zshrc"
            rm -f "$tmp"
        fi
    fi
}

gitconfig() {
    include=$DOTFILES/git/gitconfig
    git config --file "$HOME/.gitconfig" --get-all include.path 2>/dev/null | grep -Fxq "$include" && return 0
    change "add include.path $include to ~/.gitconfig" || return 0
    git config --file "$HOME/.gitconfig" --add include.path "$include"
}

layer_agents() {
    link "$DOTFILES/AGENTS.md" "$HOME/.claude/CLAUDE.md"
    [ -d "$HOME/.codex" ] && link "$DOTFILES/AGENTS.md" "$HOME/.codex/AGENTS.md"
    for rule in "$DOTFILES"/claude/rules/*.md; do
        link "$rule" "$HOME/.claude/rules/$(basename "$rule")"
    done
    claude_settings
    claude_plugins
    zshrc
    ohmyzsh
    gitconfig
    link "$DOTFILES/git/worktrunk.toml" "$CONFIG/worktrunk/config.toml"
    link "$DOTFILES/tmux/tmux.conf" "$HOME/.tmux.conf"
    link "$DOTFILES/vim/vimrc" "$HOME/.vimrc"
}

# ---------------------------------------------------------------- optional layers

# lsp_server <binary> <tool> <install command...>: install a language server with
# <tool> unless <binary> is already on PATH.
lsp_server() {
    lsp_bin=$1
    lsp_tool=$2
    shift 2
    has "$lsp_bin" && return 0
    if ! has "$lsp_tool"; then
        note "$lsp_bin not installed and $lsp_tool not found; skipped"
        return 0
    fi
    change "install $lsp_bin ($*)" || return 0
    "$@" >/dev/null 2>&1 || note "failed: $*"
}

layer_editor() {
    # Replacing a real ~/.emacs.d: keep its downloaded packages (git-ignored in the repo)
    # so the first start does not fetch everything again.
    if [ "$CHECK" = 0 ] && [ -d "$HOME/.emacs.d" ] && [ ! -L "$HOME/.emacs.d" ]; then
        for cache in elpa eln-cache tree-sitter; do
            if [ -d "$HOME/.emacs.d/$cache" ] && [ ! -e "$DOTFILES/emacs/$cache" ]; then
                cp -R "$HOME/.emacs.d/$cache" "$DOTFILES/emacs/$cache"
                say "kept $cache from the old ~/.emacs.d"
            fi
        done
    fi
    link "$DOTFILES/emacs" "$HOME/.emacs.d"
    link "$DOTFILES/bin/e" "$HOME/.local/bin/e"
    has emacs || note "emacs not found: install Emacs 30 or newer (on macOS, --mac installs it)"
    lsp_server basedpyright-langserver uv uv tool install basedpyright
    lsp_server typescript-language-server npm npm install -g typescript-language-server typescript
    lsp_server bash-language-server npm npm install -g bash-language-server
}
# sudoers_rule: let cmux-sleep-sync run `pmset -b disablesleep 0|1` without a password.
# Needs sudo, so it runs only from a terminal; otherwise it says how.
sudoers_rule() {
    dest=${DOTFILES_SUDOERS:-/etc/sudoers.d/pmset-nosleep}
    [ -e "$dest" ] && return 0
    change "install the keep-awake sudoers rule at $dest" || return 0
    if [ ! -t 0 ]; then
        note "keep-awake needs a sudoers rule: rerun ./install.sh --mac in a terminal (it renders"
        note "mac/sleep/sudoers-pmset-nosleep for $(id -un) and runs sudo install -m 0440 -o root -g wheel)"
        return 0
    fi
    rendered=$(mktemp)
    sed "s/^__USER__ /$(id -un) /" "$DOTFILES/mac/sleep/sudoers-pmset-nosleep" >"$rendered"
    if ! visudo -c -f "$rendered" >/dev/null 2>&1; then
        note "the rendered sudoers rule failed visudo -c; not installed"
    elif sudo install -m 0440 -o root -g wheel "$rendered" "$dest"; then
        say "installed $dest"
    else
        note "sudo install failed; keep-awake will log pmset errors until the rule is in place"
    fi
    rm -f "$rendered"
}

layer_mac() {
    if [ "$(uname)" != Darwin ]; then
        note "--mac: not macOS, skipped"
        return 0
    fi
    if ! has brew; then
        note "Homebrew not found: install it from https://brew.sh, then rerun --mac"
    elif ! brew bundle check --file "$DOTFILES/mac/Brewfile" >/dev/null 2>&1; then
        if change "brew bundle mac/Brewfile"; then
            brew bundle --file "$DOTFILES/mac/Brewfile" --no-upgrade || note "brew bundle failed"
        fi
    fi
    link "$DOTFILES/mac/cmux/cmux-sleep-sync" "$HOME/.local/bin/cmux-sleep-sync"
    link "$DOTFILES/mac/ghostty/config" "$CONFIG/ghostty/config"
    sudoers_rule
}

layer_cursor() {
    if [ "$(uname)" = Darwin ]; then
        cursor_user="$HOME/Library/Application Support/Cursor/User"
    else
        cursor_user="$CONFIG/Cursor/User"
    fi
    link "$DOTFILES/mac/cursor/keybindings.json" "$cursor_user/keybindings.json"
}

# ---------------------------------------------------------------- main

[ "$CHECK" = 1 ] || echo "dotfiles: installing from $DOTFILES"
layer_agents
[ "$WANT_EDITOR" = 1 ] && layer_editor
[ "$WANT_MAC" = 1 ] && layer_mac
[ "$WANT_CURSOR" = 1 ] && layer_cursor
prune_links "$HOME" "$HOME/.claude" "$HOME/.claude/skills" "$HOME/.claude/hooks" "$HOME/.claude/rules" \
    "$HOME/.codex" "$HOME/.local/bin" "$CONFIG/worktrunk" "$CONFIG/cmux" "$CONFIG/ghostty" \
    "$HOME/.cmuxterm" "$HOME/.cursor/extensions" "$HOME/Library/Application Support/Cursor/User" \
    "$CONFIG/Cursor/User"

if [ "$CHECK" = 1 ]; then
    [ "$DRIFT" = 0 ] && echo "in sync"
    exit "$DRIFT"
fi
echo "done"
