# dotfiles

My agent harness and terminal setup, for any machine: Claude Code settings,
skills and hooks; zsh and git; terminal Emacs with IDE-grade code navigation in
a cmux split, which Claude can drive. One POSIX `sh` installer, safe to rerun.

## Install

```sh
git clone <repo-url> ~/dotfiles
~/dotfiles/install.sh            # agents layer: Claude Code, zsh, git
~/dotfiles/install.sh --all      # plus --editor, --mac and --cursor
```

The clone can live anywhere; links point at wherever it is. Needs `git` and
`sh`. `jq` or `python3` merges JSON (macOS ships `python3` after the developer
tools prompt). Without `claude` on `PATH`, skills and hooks are linked
directly; rerun after installing Claude Code to switch to the plugin.

| Flag | Adds |
|---|---|
| *(none)* | `~/.claude/CLAUDE.md`, rules, merged `settings.json`, the `dotfiles` plugin marketplace (`core`, `cmux`), `~/.zshrc` line, Oh My Zsh plugins, git include, worktrunk, tmux and vim config |
| `--editor` | Emacs config at `~/.emacs.d`, the `e` command, language servers (basedpyright, TypeScript, Bash) |
| `--mac` | Homebrew bundle (cmux, Emacs, uv, …), keep-awake for cmux agents, a cmux refresh at login, Ghostty config, the pmset sudoers rule |
| `--cursor` | Emacs-style Cursor keybindings |
| `--no-plugin` | skills and hooks without the plugin marketplace (links and `settings.json` hooks); also the automatic fallback when `claude` is missing or refuses plugins |
| `--check` | change nothing; list what differs from the repo, exit 1 if anything does |

A run without layer flags reuses the layers of the last run, so a plain
`install.sh` or `install.sh --check` covers everything this machine has.
Existing files are moved aside as `<file>.bak-<timestamp>` before a link
replaces them; `settings.json` backups go to `~/.claude/backups/`.

## Daily use

- **Show code:** `e path:line` opens the file in the Emacs pane of this cmux
  workspace, starting one in a split if needed. Claude runs it when you ask to
  see a place in the code.
- **Claude in Emacs:** in the Claude pane, `/ide` → "Emacs (<project>)". Diffs
  open in Emacs; `y` accepts, `q` rejects.
- **Move between panes:** ⌥⌘ + arrows, or ⌃⌘H/J/K/L; ⌥⌘, goes back.
- **Keep the repo in sync:** `install.sh --check`, or ask Claude to check
  dotfiles drift.

Key bindings and how each piece loads: [docs/harness.md](docs/harness.md).

## Layout

```
AGENTS.md            global agent instructions (→ ~/.claude/CLAUDE.md, ~/.codex/AGENTS.md)
install.sh           the installer
claude/
  settings.json      owned keys merged into ~/.claude/settings.json
  rules/python.md    loads when a session touches Python files
claude-plugin/       the "dotfiles" plugin marketplace
  plugins/core/      skills: karpathy-guidelines, asd-ste100, rewriting-git-history, dotfiles
                     hooks: ruff + mypy after edits, pre-commit gate before commits
  plugins/cmux/      skills: link-sessions, rename-sessions; hooks: keep-awake
emacs/               ~/.emacs.d: eglot, tree-sitter, corfu, consult, monet
bin/e                open path:line in the workspace's Emacs
shell/               init.zsh (sourced from ~/.zshrc), tools, key bindings
git/                 gitconfig include, worktrunk config
mac/                 Brewfiles, cmux-sleep-sync, cmux-login-heal, sudoers rule, Ghostty, Cursor keys
tmux/, vim/          small configs
tests/               sh tests/run.sh
docs/                harness.md; design notes under docs/superpowers/
```

## Things to do by hand

- **cmux settings** (cmux 2 lets only you change these): to open files in
  Emacs from cmux ("Open in Text Editor", chat links), Settings → Code Editor →
  External Editor → Text editor: `Emacsmux` (`~/Applications/Emacsmux.app`, built by `--editor`).
  ⌘-click on a path in a terminal still opens cmux's own file page.
- **Optional plugin:** `egm`, a spec-first design review. See
  [docs/harness.md](docs/harness.md#claude-code).
- **Secrets** stay out of this repo. Keep tokens in your keychain or a local,
  untracked file sourced from `~/.zshrc`.
- **A work machine:** clone and run `install.sh`; nothing here links it to
  personal accounts.

## Tests

```sh
sh tests/run.sh               # all suites
sh tests/run.sh test_e.sh     # one suite
```

The installer suite runs against temporary home folders (with spaces in
their paths) and stub `claude`, `brew` and `sudo` commands. The Emacs suite
starts a real Emacs daemon and language server and is skipped when Emacs is
missing. Nothing can hang the suite: each file has a deadline (`TEST_DEADLINE`,
default 600 s), each Emacs call in the Emacs suite has its own, and the suite's
Emacs daemon is killed when it ends.
