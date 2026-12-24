# How the harness loads

What `install.sh` puts where, and how each tool picks it up. The installer is
safe to rerun; `install.sh --check` lists what differs from the repo and
changes nothing. A run without layer flags reuses the layers of the last run
(kept in `~/.config/dotfiles/install-flags`).

## Claude Code

| Piece | Repo | Live | Loads |
|---|---|---|---|
| Global instructions | `AGENTS.md` | `~/.claude/CLAUDE.md` (symlink) | every session |
| Python conventions | `claude/rules/python.md` | `~/.claude/rules/python.md` (symlink) | when a session touches `*.py`, `pyproject.toml` or `uv.lock` |
| Settings | `claude/settings.json` | merged into `~/.claude/settings.json` | every session |
| Skills and hooks | `claude-plugin/` | `dotfiles` marketplace, plugins `core` and `cmux` | every session |

**Settings are merged, not linked.** Claude Code writes to `settings.json`
too, so the installer merges only the keys the repo sets: objects merge with
the repo winning, `permissions.allow` keeps every entry from both, and old
hook entries from earlier versions of this repo are removed. Before each
merge the live file is copied to `~/.claude/backups/`.

**Python code navigation** in Claude Code comes from the `core` plugin: `.lsp.json`
starts `uvx ty server`. The official `pyright-lsp` plugin is off, because only one
server can handle `.py` files. `--no-plugin` machines get no Python server. To go back
to pyright, delete `.lsp.json`, set `pyright-lsp` to `true` and install `pyright`.

**Plugins set to `false`** in `claude/settings.json` are ones this setup does not
use. The merge never deletes keys, so `false` is what turns them off on a machine
that already has them.

**The plugin marketplace is this checkout.** `claude plugin marketplace add
<checkout>/claude-plugin` registers it as a directory marketplace. After you
edit a skill or hook (or pull), run `install.sh` again (it runs `claude plugin
update`) and start a new session.

| Plugin | Skills | Hooks |
|---|---|---|
| `core` | `karpathy-guidelines`, `asd-ste100`, `rewriting-git-history`, `dotfiles` | `python-check.sh` after Write/Edit (ruff + mypy --strict on `.py` files); `precommit-gate.sh` before `git commit` (the repo's pre-commit hooks); `direnv-env.sh` at session start and on `cd` (the folder's `.envrc` reaches Claude's commands) |
| `cmux` | none | `keep-awake.sh` on prompt, stop and session end (runs `cmux-sleep-sync` when `--mac` linked it) |

Sessions message each other with Claude Code's own
[cross-session messaging](https://code.claude.com/docs/en/cross-session-messaging):
ask Claude to tell or ask another session, or type `@` and its name. `/rename` sets that
name, and `/list-agents` shows who can be reached.

**Worktrees made by Claude Code** (`--worktree`, background sessions, isolated subagents)
link the main checkout's `.venv` through `worktree.symlinkDirectories`, as
`git/worktrunk.toml` does for `wt`.

`install.sh --no-plugin` skips the marketplace: it links the skill folders
into `~/.claude/skills/` and writes the same hooks into `settings.json` with
repo paths. The installer does the same by itself when `claude` is missing or
refuses the plugins (a managed machine), and says so. In plugin mode, skill
folders the plugin now provides (links, or real copies made by hand) are moved
to `~/.claude/backups/skills/` so they do not load twice.

**Optional plugin, not installed:** `egm`
([google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model)),
a spec-first design review: a full-context "elephant" agent drafts a spec and
fresh-context "goldfish" subagents review it for unstated assumptions. For
design-heavy features, not small fixes; it overlaps with `superpowers`
planning. To add it:

```sh
claude plugin marketplace add google/elephant-goldfish-model && claude plugin install egm@egm
```

**Drift:** run `install.sh --check`, or ask Claude to "check dotfiles drift"
(the `dotfiles` skill). For each line it decides which side is right, then
commits or reapplies.

## Codex

When `~/.codex` exists, `AGENTS.md` is also linked to `~/.codex/AGENTS.md`.

## zsh and git

`~/.zshrc` gets one line that sources `shell/init.zsh`. That file adds
`~/.local/bin` to `PATH`, loads `shell/terminal-tools.zsh` (`fif`, `p`, zoxide's `z`), the
macOS sleep helpers (`sleep-disabled`, `sleep-enabled`, `sleep-status`) and
`shell/zsh-keys.zsh` (Emacs line editing). When Oh My Zsh is installed, the
installer adds zsh-autosuggestions and zsh-syntax-highlighting, and makes `~/.zshrc`
load Oh My Zsh only in interactive shells. Claude Code reads `~/.zshrc` in a
non-interactive shell, so it skips Oh My Zsh's aliases and functions but keeps your
exports and `init.zsh`.

`~/.gitconfig` includes `git/gitconfig`: delta as pager and diff filter when it is
installed (less and cat otherwise), zdiff3 conflicts.
`git/worktrunk.toml` is linked to `~/.config/worktrunk/config.toml`.

## Emacs in cmux (`--editor`)

`emacs/` is linked to `~/.emacs.d`; `bin/e` to `~/.local/bin/e`. The config
needs Emacs 30 or newer. eglot starts a language server for each project
file: ty (else basedpyright or pyright) for Python, typescript-language-server,
bash-language-server. `--editor` installs the missing ones.

**`e path:line`** opens a file in the Emacs of the current cmux workspace.
Each workspace's Emacs runs a server named `cmux-<workspace id>`; when none
runs yet, `e` starts Emacs in a split on the right. It also takes
`path:line:col`, `+line path` and `file://` URLs. PDFs, images and HTML go to
the system opener. Outside cmux it opens Emacs in the current terminal. It
finds the server's socket even from agent sessions (Chief, acpmux), which run
with another `TMPDIR` than cmux terminals.

**Claude drives Emacs through monet.** Opening a project file starts an IDE
server for that project. In the Claude pane, run `/ide` and pick
"Emacs (<project>)". Claude can then open files, show diffs in Emacs (`y`
accepts, `q` rejects), and read the selection and diagnostics.

**Markdown and HTML preview: `C-c v`.** In a Markdown or HTML buffer, `C-c v`
saves it and shows it rendered in a cmux page in the pane to the right of Emacs
(a new pane when there is none): GitHub-style Markdown with highlighted code
and tables, HTML in cmux's browser. Every later save refreshes the page, until
you close it; focus stays in Emacs. cmux pages do not reload when their file
changes, so `bin/cmux-preview` (linked to `~/.local/bin`) swaps a Markdown page
for a fresh one, in about 0.2 s, and reloads an HTML browser tab in place. A
new HTML tab in a pane that already shows another page stays behind it: click
its tab once. `README.md` opens in `gfm-mode`, other `.md` files in
`markdown-mode`. Outside cmux, `C-c v` uses the default browser (HTML) or
markdown-mode's preview.

**Clicking a file path (cmux 2).** cmux 0.65 ran a command on ⌘-click
(`app.preferredEditor` = `e`), so ⌘-click on `path:line` landed on that line
in Emacs. cmux 2 opens ⌘-clicked files in its own file page instead, and its
Text Editor setting (`files.textEditor`) takes only an app. So, on macOS,
`--editor` builds **`~/Applications/Emacsmux.app`**
(`mac/emacsmux/main.applescript`): it hands each file it gets to
`E_WORKSPACE=focused e`, which opens it in the Emacs of the focused workspace
(a split on the right when none runs). Only you can set the setting, once:

1. cmux Settings (⌘,) → **Code Editor** → **External Editor** → **Text
   editor**: `Emacsmux`. The bare name is enough: macOS finds the app in
   `~/Applications`. (Until 2026-12-18 it was `Emacs in cmux.app`; `install.sh`
   removes that build.)
2. Then these open in Emacs: `cmux file open --where editor --path FILE`, the
   link menu's **Open in Text Editor** on cmux pages and chat links, and, with
   **Open File Citations in Text Editor**
   (`agentPane.links.openCitationsInEditor`, on here since 2026-12-18; an
   agent may set it), a click on a `file:line` link in an agent chat.

The terminal's own right-click menu has no "Open in Text Editor" (it offers
Copy, Paste, Split, "Open Current Directory In…", Clear), and ⌘-click on a path
in a terminal opens cmux's file page. From a terminal, use `e path:line`.

cmux passes a line only to VS Code, Cursor, Windsurf and Zed, so this route
opens the file at its top; for a line, use `e path:line`. See
[cmux-issues.md](cmux-issues.md) entry 2 for the fix to ask for.

| Keys | Where | Does |
|---|---|---|
| ⌥⌘←/→/↑/↓ or ⌃⌘H/J/K/L | cmux | move to the pane on that side |
| ⌘' | cmux | Go to Last Location; bound live with `cmux settings set shortcuts.bindings.focusHistoryLast "cmd+'"`. Run from the CLI it did not move focus between panes; on screen untested |
| ⌥⌘, / ⌥⌘. | cmux | back / forward through focused panes |
| ⌃⌘1…9 | cmux | jump to pane N |
| `M-.` / `M-?` / `M-,` | Emacs | definition / references / back |
| `C-c c r` / `a` / `f` | Emacs | rename / code actions / format |
| `C-c c i` / `C-c c s` | Emacs | symbols in this file / in the project |
| `C-c m m` / `C-c m l` | Emacs | send the region to Claude / list monet sessions |
| `C-c s` / `C-c h o` | Emacs | search the project (ripgrep) / lines in this buffer |
| `C-.` | Emacs | actions on the thing at point (embark) |
| `C-c g` / `C-c e` | Emacs | magit / treemacs |
| `C-c v` | Emacs | Markdown / HTML preview beside Emacs, refreshed on save |

Left Option is Meta (`mac/ghostty/config`), so `M-x` works; `ESC x` always does.

## macOS (`--mac`)

- Homebrew: installs the `mac/Brewfile` entries (cmux, Emacs, uv, node, jq,
  ripgrep, …) whose command or app is missing; each line's comment starts with
  the command or app path that shows it is there. Tools that came another way
  (Apple's git, uv's own installer) are left alone, and nothing is upgraded.
  `mac/Brewfile.extras` holds Cursor and snyk; install those by hand.
- **Keep-awake:** while any agent in cmux is working, `cmux-sleep-sync` sets
  `pmset disablesleep 1`, so the Mac stays awake with the lid closed. When none
  is working, it turns sleep back on, but only if it turned it off itself. It
  needs the sudoers rule in `mac/sleep/sudoers-pmset-nosleep`; `--mac` installs
  it when run from a terminal. Log: `~/Library/Logs/cmux-sleep-sync.log`.
- **Login refresh:** cmux 2's background servers outlive a log out and stay in the
  ended login, where they and all they start cannot read the keychain: Chief's
  turns fail and `claude` in a new tab is not logged in. `cmux-login-heal` runs
  once at each login and stops only the servers of an older login; open terminals
  stay, and the app starts new servers. A tab opened before the log out stays signed
  out: open a new one. `--mac` links its LaunchAgent, which counts from the next
  login. By hand: `cmux-login-heal --dry-run`, then without the flag (it cuts a
  running Chief turn). Log: `~/Library/Logs/cmux-login-heal.log`.

## Cursor (`--cursor`)

Links the Emacs-style keybindings `mac/cursor/keybindings.json` into Cursor's
user folder. The table is in `mac/cursor/KEYBINDINGS.md`.
