# Dotfiles restructure: agent harness first

Status: approved 2026-12-16 (the user said to start the build). Calls marked **(my call)** were not decided by the user; check them.

## Decisions after review (2026-12-16)

- Open questions resolved as my calls: the Cursor settings merge, the two JSON tasks and `jsonstr.js` are dropped (never deployed); the third-party plugin list stays unchanged until the user prunes it.
- `link-sessions` and `rename-sessions` stay two skills in the `cmux` plugin. Merging them would change the triggers the work laptop relies on.
- `tmux/` and `vim/` stay (small, portable). The worktrunk config moves to `git/worktrunk.toml` without the `update-workspace.py` hooks; its CLAUDE.md, shared `.venv` and direnv hooks stay.
- The one-line "use uv, never pip/venv/poetry" rule stays always-loaded in `AGENTS.md`, because it matters before any `.py` file is read. The rest of the Python conventions go path-scoped.
- Spike findings (live cmux, 2026-12-16): eglot + pyright navigation works in a cmux split; ⌘-click reaches the editor command only with `app.openSupportedFilesInCmux: false`, so `bin/e` hands non-text files (PDF, images, HTML, video) to `open`; moving between Emacs and Claude panes uses cmux's own keys (⌥⌘ + arrows, ⌘[ back), plus "Focus last" bound to ⌘'; the real ⌘-click argv and `/ide` against monet are still to be confirmed by the user.

## Intent

The repo grew Cursor-first and macOS-first (Cursor is the largest area: 24 commits, ~1,000 lines), but the user works almost entirely in Claude Code CLI inside cmux, plus Chrome and Slack. They want:

- the repo usable on any machine with near-zero configuration: clone, one command, start `claude`;
- the agent harness (instructions, skills, hooks, settings) as the core of the repo, more than Cursor;
- code browsing **inside cmux**: terminal Emacs in a split, with LSP navigation (definition, references, types) for Python, JS and anything else that has a server; cmux routes file opens to that Emacs; Claude can drive it. Reason: keep all the familiar Emacs tricks.

## Evidence this design rests on

From the 2026-12-14/15 audit and usage analysis (this Mac only; the work laptop's usage is not visible):

- 3,049 of 3,049 cmux agent-hook events since 2026-10-31 came from Claude. Codex, cursor-agent and Hermes: 0 sessions since June.
- Shell `cursor` calls: 47 in Feb–Apr, 4 since June. 43% of files opened in Cursor were Markdown.
- `ccs` started a session 6 times (Aug 30 – Oct 19), never since cmux.
- Pays off: `python-check` hook (23 corrections/month), LSP diagnostics plugins, cmux hooks, `cmux-sleep-sync`, global `CLAUDE.md`, browser automation (claude-in-chrome, playwright).
- Dead in the repo: the `mcpServers` block in `claude/settings.json` (never loads), Cursor MCP merge (GitLens gone), `test-navigator` (not loaded since Nov 3), `update-workspace.py` (never configured), Cursor settings merge and tasks (never deployed).
- Live-only, not in the repo: `rewriting-git-history` skill; a newer `asd-ste100` synced from claude.ai.
- About 7 different apply mechanisms (symlink, copy-once, generated merge, add-only merge, rc appends, CLI installs, third-party writers); one 249-line Homebrew-only `setup.sh`; a drift checker covering 3 of ~15 surfaces.
- Emacs 30.2 + bundled eglot + installed pyright passed a headless test: cross-file definition, references, hover.
- cmux ⌘-click runs `app.preferredEditor` via `/bin/sh` from the GUI process; it rejects terminal editors (`emacs -nw`, `vim`) but allows `emacs` and `emacsclient`. **Untested in the live app.**

## Goals

1. New machine (personal Mac, Linux box, corporate work laptop): `git clone <repo> ~/dotfiles && ~/dotfiles/install.sh` gives a working harness on the next `claude` start. Flags add optional layers.
2. The agents layer runs on Linux and in containers without Homebrew: needs only `sh`, `git`, and `jq` (or `python3`).
3. One apply mechanism per kind of file, and `install.sh --check` reports any drift. The repo is the single source of truth for everything it manages.
4. Code browsing inside cmux, as described in Intent.
5. Keep what earns its keep, including things used on the work laptop: `karpathy-guidelines`, `link-sessions`, `rename-sessions`, `cmux-sleep-sync`, the `egm` optional-plugin entry, the Emacs-style Cursor keybindings.

## Non-goals

- Support for Codex, Hermes or cursor-agent beyond linking the shared instructions file as `~/.codex/AGENTS.md`.
- Slack integration (cmux notifications already cover alerts).
- Cursor as an IDE. Only its keybindings stay, as an optional module.
- Linking the work laptop to personal accounts or claude.ai sync. It gets the repo by clone/download and runs the installer.
- Local shellcheck or pre-commit hooks (parked, not rejected).
- Rewriting `ccs` in any language: cmux replaced it.

## Anti-goals

- A new machine needing more than clone + one command (+ optional flags).
- Overwriting files that Claude Code or cmux also write: `~/.claude/settings.json`, `~/.claude.json`, `~/.codex/hooks.json`, `~/.cursor/hooks.json`, `~/.cmuxterm/`. Merge owned keys only.
- A migration step that leaves this Mac without a working Claude/cmux setup.
- Secrets in the repo; tokens exported to every process.

## Constraints

- macOS on Apple Silicon is primary; Linux secondary; the work laptop is corporate and may block plugin marketplaces or personal GitHub repos, or enforce managed settings.
- zsh (Oh My Zsh on the Mac). Installer in POSIX `sh`.
- User conventions: Python via `uv`, `ruff`, `mypy --strict`, Google docstrings (enforced by the `python-check` hook).
- `cmux hooks setup` writes its own hooks into several agents' configs. Leave those to cmux; re-run it after install on Macs with cmux.
- Claude Code deletes transcripts after 30 days by default.

## Approaches

1. **Harness as a Claude Code plugin marketplace inside the repo, plus a small layered installer. (picked)** Skills, hooks and commands live in `claude-plugin/`. Claude installs and updates the plugin itself once the owned settings register it. The installer handles only what a plugin cannot carry: the instructions file, owned settings keys, shell/git/editor/cmux config. On machines that block plugins, `--no-plugin` links the same skill and hook files directly. Optional: add the repo at claude.ai to reach cloud sessions (personal account only).
2. **Same cleanup with plain symlinks, no plugin.** Simplest, but nothing reaches cloud sessions and per-skill links remain.
3. **chezmoi or mise manages everything.** Templating and merging built in, but a new tool to learn; mise's dotfiles features are ~6 months old.

Picked 1 in conversation on 2026-12-16: it fits a Claude-only workflow, needs no new tool, and keeps a plain-file fallback for the work laptop.

## Design

### Layout

```
dotfiles/
  install.sh               entry point (POSIX sh); see flags below
  AGENTS.md                canonical global instructions
  claude/
    settings.json          ONLY the keys this repo owns; merged into the live file
    rules/python.md        Python conventions, path-scoped (*.py, pyproject.toml, uv.lock)
  claude-plugin/
    .claude-plugin/marketplace.json
    plugins/core/          hooks: python-check, precommit-gate; skills: karpathy-guidelines,
                           rewriting-git-history, asd-ste100, dotfiles (was dotfiles-drift)
    plugins/cmux/          skill: cmux-sessions (link-sessions + rename-sessions merged)
  shell/                   portable zsh snippets (terminal tools, Emacs keymap)
  git/gitconfig
  emacs/                   the Emacs config (moved from ~/.emacs.d, history kept)
  bin/e                    open path[:line[:col]] in this workspace's Emacs
  mac/
    Brewfile               (+ Brewfile.extras)
    cmux/                  cmux.json, automations.json, cmux-sleep-sync
    ghostty/config         macos-option-as-alt = left, …
    sleep/                 macos-sleep.zsh, sudoers-pmset-nosleep
    cursor/                keybindings.json (+ KEYBINDINGS.md, generated)
  docs/harness.md          how the pieces work (replaces the 5 current docs)
  README.md                what this is, install, layout, flags (~100 lines)
```

### install.sh

- Default (agents layer, any OS): link `AGENTS.md` → `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`; link `claude/rules/*`; merge `claude/settings.json` owned keys into `~/.claude/settings.json`; register the plugin marketplace and enable its plugins (or `--no-plugin`: link skills into `~/.claude/skills/<name>` and merge hook entries into settings); source `shell/*.zsh` and include `git/gitconfig` without taking ownership of `~/.zshrc` or `~/.gitconfig`.
- `--editor`: link `emacs/` as the Emacs config directory; link `bin/e`; install language servers with whatever exists (`uv tool`, `npm -g`, `brew`). Does not install Emacs itself on Linux.
- `--mac`: `brew bundle` from `mac/Brewfile`; link cmux config and automations, `cmux-sleep-sync`, Ghostty config; offer the sudoers rule (needs sudo, prompts); remind to run `cmux hooks setup`.
- `--cursor`: link the Cursor keybindings.
- `--all`: everything (this Mac). `--check`: change nothing, print every link, merge and install it would make (replaces `check-drift.py`).
- Idempotent. Before replacing a real file, back it up with a timestamp. Never write through a symlink into the repo. Prune links it created that now point at removed repo files.
- JSON merge: `jq`; fall back to `python3` if `jq` is missing.

### Harness

- `AGENTS.md`: agent-neutral rules plus the cmux agent-message rule (needed always-loaded so receiving works). Python conventions move to `claude/rules/python.md` with `paths:` frontmatter so they load only for Python work **(my call; verify the rules feature during the build)**.
- Owned settings keys **(my call)**: `extraKnownMarketplaces`, `enabledPlugins`, `permissions.allow` entries the harness needs, `env`, `cleanupPeriodDays` (90, so ~3 months of transcripts stay reviewable), and the current language/voice/tui preferences. Not owned: `model`, `effortLevel`, `modelSettings` (machine- and plan-specific).
- Remove the dead `mcpServers` block and `plugins.txt` (replaced by `enabledPlugins`; keep the `egm` entry as a commented optional in `docs/harness.md` or as a disabled entry).
- Hook fixes: `python-check` exits 0 (or uses `uvx ruff`) when ruff is missing; `precommit-gate` resolves the repo from `git -C`/`cd` in the command and stops matching `commit` inside other commands; drop `notify.sh` **(my call: it does nothing in cmux and fails on Linux)**.
- Skills: one home each. `asd-ste100` lives in the repo, updated from the newer claude.ai copy; the user then disables the claude.ai copy so it does not load twice **(my call; the work laptop gets no claude.ai sync, so the repo must hold it)**. `rewriting-git-history` moves into the repo.
- Third-party plugins: keep today's list until the user prunes it (this Mac shows no use of github, context7, commit-commands, feature-dev, claude-code-setup, greptile, claude-api, but the work laptop may).

### Editor module (code browsing in cmux)

- Version policy: latest stable Emacs from the package manager (Homebrew today: 31.1, upgraded with `brew upgrade`); no development builds. The config supports Emacs 30+ so Linux LTS distros work; 31-only features (TTY child frames for completion popups, default mouse support) are enabled by version check.
- `~/.emacs.d` moves into `emacs/` with its history (`git subtree`) **(my call)**; the installer links it.
- LSP: `eglot-ensure` for every programming mode that has a server on PATH; tree-sitter grammars install automatically. Python navigation server: basedpyright or `ty` (both add inlay hints and type hierarchy that pyright lacks); ruff stays as formatter/linter. TypeScript: typescript-language-server. Builder picks the Python server after a navigation test.
- Navigation UX: consult-xref for definition/reference lists, consult-imenu and consult-eglot for symbols, breadcrumb header, `xterm-mouse-mode`.
- One Emacs server per cmux workspace, named from `CMUX_WORKSPACE_ID`, running in a split. `bin/e path[:line[:col]]`: find that workspace's server and run `emacsclient -n +L:C path`, focusing its split; if none is running, start one with `cmux new-split right --command …`. Outside cmux it falls back to `emacsclient -t` (works in tmux over SSH).
- cmux `app.preferredEditor` = absolute path of `bin/e` (the GUI process has a minimal PATH), so ⌘-click on `path:line` lands in that Emacs. `.md` and `.html` keep cmux's built-in viewer and browser.
- Ghostty `macos-option-as-alt = left` so Option is Meta in cmux.
- Claude ↔ Emacs: simple path, `AGENTS.md` tells agents to show code with `e path:line`; full path, the `monet` package implements Claude Code's IDE protocol so `/ide` from a neighbouring pane can open files and diffs and read selection and diagnostics.
- **Spike first:** before the module is built, try ⌘-click → wrapper → `emacsclient` in the live cmux app, with backups of `cmux.json`. If cmux will not route there, ⌘-click keeps its default and `e` is the entry point.

### Removed

`shell/claude-session.zsh` (`ccs`), `cursor/extensions/test-navigator` + `docs/test-navigation.md`, `cursor/mcp.json` + `scripts/merge-cursor-mcp.py`, `bin/update-workspace.py`, `templates/python-project/.vscode`, `scripts/setup.sh` + `scripts/claude-setup.sh` + `scripts/ohmyzsh-setup.sh` (replaced by `install.sh`), the stale docs, and the README keybindings table (moved to `mac/cursor/KEYBINDINGS.md`). Git history keeps all of it. Cursor settings merge, tasks and `jsonstr.js`: see the open question below.

### CI

Shellcheck every shell file (including hooks and `bin/`), validate JSON, and run `install.sh --check` plus a real default install in a Linux container, so the agents layer stays portable.

### Migration order

Each step leaves this Mac working; verify with `install.sh --check` and a fresh `claude` session in cmux.

1. Spike ⌘-click → Emacs.
2. Quick fixes in place: dead `mcpServers` block, `python-check` ruff guard.
3. `install.sh` agents layer + new layout; switch this Mac over (replace old links).
4. Plugin marketplace; move skills and hooks into it.
5. `--mac`, `--editor`, `--cursor` layers; Emacs subtree.
6. Delete removed pieces; rewrite README and docs; CI.

### Outside the repo (user actions)

- Remove `export GITHUB_PERSONAL_ACCESS_TOKEN=$(gh auth token)` from `~/.zshrc`; it hands the token to every agent and tool process.
- Disable the claude.ai copy of `asd-ste100` after the repo copy is updated.

## Left to the builder

- How the marketplace is registered (local checkout path vs GitHub source), chosen by testing that repo edits reach Claude without manual reinstalls and that it works offline on a corporate machine.
- The Python navigation server, after a definition/references/hover/inlay-hint test.
- Exact file names inside the layout, the `jq`/`python3` fallback, test approach.

## Open questions for the user

- Cursor extras beyond keybindings: keep or drop the settings merge, the two JSON tasks and `jsonstr.js`?
- Plugin pruning: which of github, context7, commit-commands, feature-dev, claude-code-setup, greptile, claude-api do you use on the work laptop?
