# Dotfiles restructure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn `~/dotfiles` into a clone-and-run harness: `install.sh` (POSIX sh) sets up the Claude Code harness on any machine, and optional layers add the Emacs-in-cmux editor, macOS/cmux config and Cursor keybindings.

**Architecture:** Skills and hooks ship as a Claude Code plugin marketplace inside the repo (`claude-plugin/`, registered as a local directory, so edits apply on the next session). `install.sh` does only what a plugin cannot: link instruction/rule files, merge the repo's owned keys into `~/.claude/settings.json`, add one source line to `~/.zshrc`, one include to `~/.gitconfig`, and per-layer links. Every action goes through helpers that also implement `--check`.

**Tech Stack:** POSIX sh, jq (python3 fallback), Claude Code plugins, Emacs 30+/31 with eglot + monet, cmux, Homebrew on macOS.

**Spec:** `docs/superpowers/specs/2026-12-16-dotfiles-restructure-design.md`

## Global Constraints

- `install.sh` and `bin/e` are POSIX `sh`; hooks may stay bash (they already need jq). Default layer needs only `sh`, `git`, and `jq` or `python3`.
- Never overwrite a real file: move it to `<path>.bak-<YYYYMMDD-HHMMSS>` first. Never write through a symlink into the repo.
- `~/.claude/settings.json`: merge owned keys only. Not owned: `model`, `effortLevel`, `modelSettings`, hooks that are not ours (cmux writes its own).
- `cleanupPeriodDays` = 90. Marketplace name `dotfiles`; plugins `core` and `cmux`.
- Emacs config supports Emacs 30+; 31-only behavior behind `(>= emacs-major-version 31)`.
- cmux "Focus last" shortcut: `cmd+'`. cmux `preferredEditor`: `$HOME/.local/bin/e`.
- No secrets in the repo. Commit or push only on the build branch; no push.

## Review Focus

- A real file (not a link) already at a link target, e.g. `~/.claude/CLAUDE.md` or `~/.emacs.d`: it is moved to a timestamped backup, never deleted. Test in Task 3.
- Live `settings.json` holds keys from Claude/cmux (`model`, a cmux hook entry): they survive every merge unchanged. Test in Task 3.
- Paths with spaces (`~/Library/Application Support/Cursor/User`, `file://` URLs with `%20`): links and `e` work. Tests in Tasks 3 and 5.
- A machine without `jq`: the python3 fallback gives the same merged settings. Test in Task 3.
- ⌘-click on a PDF/image/HTML: `e` hands it to `open`, not Emacs. Test in Task 5.

---

### Task 0: Workspace and spec updates

**Files:**
- Modify: `docs/superpowers/specs/2026-12-16-dotfiles-restructure-design.md`

- [ ] Create the build worktree with superpowers:using-git-worktrees on branch `restructure-design`; the main worktree at `~/dotfiles` goes back to `main` (it stays the live config source until Task 8).
- [ ] Record in the spec: status approved 2026-12-16 ("start" from the user); open questions resolved as calls — Cursor settings merge, tasks and `jsonstr.js` dropped (never deployed); third-party plugin list kept unchanged; `link-sessions` and `rename-sessions` stay two skills (no merge: avoids changing triggers used on the work laptop); `tmux/` and `vim/` kept; worktrunk config moves to `git/worktrunk.toml` without the `update-workspace.py` hooks; the uv/pip line stays always-loaded in `AGENTS.md`, the rest of the Python rules go path-scoped; spike findings (Emacs pane navigation = cmux ⌥⌘arrows / ⌘[ / ⌘' "Focus last"; `openSupportedFilesInCmux:false` needed so ⌘-click reaches `e`; non-text files go to `open`).
- [ ] Commit: `docs: record decisions and spike findings in the restructure design`

### Task 1: Hook fixes and test harness

**Files:**
- Move: `claude/hooks/{python-check,precommit-gate}.sh` → `claude-plugin/plugins/core/hooks/`
- Delete: `claude/hooks/notify.sh`
- Create: `tests/lib.sh`, `tests/run.sh`, `tests/test_hooks.sh`

**Interfaces:**
- Produces: `tests/lib.sh` with `assert_eq <expected> <actual> <msg>`, `assert_contains <haystack> <needle> <msg>`, `assert_link <path> <target>`, `fail <msg>`; `tests/run.sh` runs every `tests/test_*.sh`, prints PASS/FAIL per file, exits non-zero on any failure.
- Produces: `precommit-gate.sh` honours `PRECOMMIT_GATE_DRY_RUN=1`: when the command is a commit it prints `gate: <repo root>` and exits 0 without linting or testing.

- [ ] **Write failing tests** in `tests/test_hooks.sh` (feed JSON on stdin, `cwd` = a temp git repo with a subdir `sub` that is its own repo):
  - `git commit -m x` → output `gate: <repo>`
  - `cd sub && git commit -m x` → `gate: <repo>/sub`
  - `git -C <repo>/sub commit` → `gate: <repo>/sub`
  - `git log --grep commit`, `echo git commit`, `git commit-tree abc` → no output, exit 0
  - `python-check.sh` with PATH lacking `ruff` on a valid `.py` file → exit 0, no output
- [ ] Run `sh tests/run.sh` → the new cases FAIL.
- [ ] Fix `precommit-gate.sh`: split the command on `&&`, `||`, `;`, `|`, newline; track `cd <dir>`; a segment is a commit only when its first word is `git`, followed by any of `-C <dir>` / `-c <kv>` / `--no-pager` / `--git-dir=…` / `--work-tree=…`, then the word `commit`. Resolve the repo from the effective dir.
- [ ] Fix `python-check.sh`: use `ruff` if on PATH, else `uvx ruff` if `uvx` exists, else skip the ruff steps; keep mypy logic.
- [ ] Run `sh tests/run.sh` → PASS. Commit: `fix: stop precommit-gate false positives and guard python-check without ruff`

### Task 2: Plugin marketplace

**Files:**
- Create: `claude-plugin/.claude-plugin/marketplace.json` (name `dotfiles`, plugins `core`, `cmux` with relative sources)
- Create: `claude-plugin/plugins/core/.claude-plugin/plugin.json`, `claude-plugin/plugins/core/hooks/hooks.json`
- Create: `claude-plugin/plugins/cmux/.claude-plugin/plugin.json`
- Move: `claude/skills/{karpathy-guidelines,asd-ste100}` → `claude-plugin/plugins/core/skills/`; `claude/skills/{link-sessions,rename-sessions}` → `claude-plugin/plugins/cmux/skills/`
- Copy in: `~/.claude/skills/rewriting-git-history` → `core/skills/`; the claude.ai-synced `asd-ste100` (newer) over the repo copy
- Replace: `claude/skills/dotfiles-drift` → `core/skills/dotfiles/SKILL.md` (workflow: run `install.sh --check`, pick direction per drift line, commit; no Python checker)

**Interfaces:**
- Produces: install ids `core@dotfiles`, `cmux@dotfiles`; hooks reference `${CLAUDE_PLUGIN_ROOT}/hooks/<name>.sh` (PostToolUse `Write|Edit` → python-check, timeout 90; PreToolUse `Bash` → precommit-gate, timeout 300; status messages as today).

- [ ] Create the files; `claude plugin validate claude-plugin` and `claude plugin validate claude-plugin/plugins/core` (and cmux) → `✔ Validation passed`.
- [ ] Register in a throwaway config dir: `CLAUDE_CONFIG_DIR=<scratch> claude plugin marketplace add ./claude-plugin` then `claude plugin install core@dotfiles` and `cmux@dotfiles`; `claude plugin details core` lists 4 skills and 2 hooks. Note the `extraKnownMarketplaces` entry it wrote (source type and path) for Task 3.
- [ ] Commit: `feat: ship skills and hooks as the dotfiles plugin marketplace`

### Task 3: install.sh agents layer and --check

**Files:**
- Create: `install.sh`, `AGENTS.md`, `claude/rules/python.md`, `tests/test_install.sh`
- Modify: `claude/settings.json` (owned keys only)
- Move: `worktrunk/config.toml` → `git/worktrunk.toml` (drop `post-start`/`post-remove`)
- Create: `shell/init.zsh` (sources `terminal-tools.zsh`, `zsh-keys.zsh`, and on macOS `mac/sleep/macos-sleep.zsh`; resolves the repo from `${0:A:h:h}`)

**Interfaces:**
- Produces: `install.sh [--editor] [--mac] [--cursor] [--all] [--check] [--no-plugin] [-h]`; env `DOTFILES` (default: script dir), `HOME`. Exit 0 = done / in sync; `--check` exits 1 when anything would change and prints one `would <action> <target>` line per change.
- Produces helpers other layers use: `link <src> <dest>` (backup real files, replace links, mkdir parents), `ensure_line <file> <marker> <line>`, `merge_json <repo-json> <live-json>`, `prune_links <dir>...` (remove symlinks into `$DOTFILES` whose target is gone).
- Default layer actions: link `AGENTS.md` → `~/.claude/CLAUDE.md` (and `~/.codex/AGENTS.md` when `~/.codex` exists); link `claude/rules/*.md` → `~/.claude/rules/`; merge settings; plugin registration via `claude plugin marketplace add "$DOTFILES/claude-plugin"` + `claude plugin install core@dotfiles cmux@dotfiles` when `claude` exists (skipped with a note otherwise); `--no-plugin`: link each skill dir into `~/.claude/skills/<name>` and merge hook entries pointing at `$DOTFILES/claude-plugin/plugins/core/hooks/*.sh`; `~/.zshrc` gets one line `[ -f "$DOTFILES/shell/init.zsh" ] && source "$DOTFILES/shell/init.zsh"` and loses old lines sourcing `$DOTFILES/shell/*.zsh`; Oh My Zsh plugins (port of `scripts/ohmyzsh-setup.sh`) when OMZ exists; `git config --global --add include.path $DOTFILES/git/gitconfig` once; links `git/worktrunk.toml` → `~/.config/worktrunk/config.toml`, `tmux/tmux.conf` → `~/.tmux.conf`, `vim/vimrc` → `~/.vimrc`; prune dangling links in `~/.claude{,/skills,/hooks,/rules}`, `~/.codex`, `~/.local/bin`, `~/.config/{worktrunk,cmux,ghostty}`, `~/.cmuxterm`, `~/.cursor/extensions`, Cursor User dir, `~`.
- Settings merge: objects merge recursively with repo winning; `permissions.allow` = union; then remove legacy entries: hook commands containing `/.claude/hooks/` and `mcpServers.ruff` / `mcpServers.pytest` (drop `mcpServers` if left empty).
- Owned keys in `claude/settings.json`: `attribution`, `permissions.allow` (`WebSearch`, `WebFetch`), `enabledPlugins` (today's 11 + `core@dotfiles`, `cmux@dotfiles`), `extraKnownMarketplaces` (`anthropic-agent-skills`; `dotfiles` is added by the CLI step), `cleanupPeriodDays` 90, `language`, `tui`, `voice`, `voiceEnabled`, `agentPushNotifEnabled`, `skipWorkflowUsageWarning`, `enableLsp`.
- `AGENTS.md`: always-on rules: uv-only Python line; cmux agent-message rule; "to show the user code, run `e path:line`". `claude/rules/python.md`: `paths: ["**/*.py", "**/pyproject.toml", "**/uv.lock"]` + today's Python conventions.

- [ ] **Write failing tests** in `tests/test_install.sh` (temp `HOME`, stub `claude` on PATH that appends its args to a log):
  - fresh run → `~/.claude/CLAUDE.md` links to `AGENTS.md`; `~/.claude/rules/python.md` linked; stub log has `plugin marketplace add <repo>/claude-plugin`
  - pre-seeded settings `{"model":"x","hooks":{"Stop":[{"hooks":[{"command":"cmux-hook"}]},{"hooks":[{"command":"\"$HOME/.claude/hooks/notify.sh\""}]}]},"permissions":{"allow":["Bash(ls:*)"]},"mcpServers":{"ruff":{}}}` → after run: `model` = `x`, cmux hook kept, notify hook gone, allow = `Bash(ls:*)`, `WebSearch`, `WebFetch`, no `mcpServers`, `cleanupPeriodDays` = 90
  - same result with `jq` hidden from PATH (python3 fallback)
  - a real file at `~/.claude/CLAUDE.md` → moved to `CLAUDE.md.bak-*`, content intact
  - second run → `.zshrc` has exactly one `shell/init.zsh` line; `--check` exits 0
  - delete `~/.vimrc` → `--check` exits 1 and prints `would link`; link `~/.claude/skills/gone` → `$DOTFILES/nope` → removed after run
  - `--no-plugin` → `~/.claude/skills/karpathy-guidelines` linked; settings has a PostToolUse hook pointing at `$DOTFILES/claude-plugin/plugins/core/hooks/python-check.sh`
  - `--cursor` with Cursor dir under a path containing a space → link created
- [ ] Run `sh tests/run.sh` → FAIL. Implement. Run → PASS.
- [ ] Commit: `feat: add layered install.sh with --check, replacing the setup scripts`

### Task 4: Editor layer — Emacs config in the repo

**Files:**
- Subtree: `git subtree add --prefix=emacs ~/.emacs.d master` (history kept)
- Modify: `emacs/init.el`, `emacs/development/python-config.el`, `emacs/.gitignore` (+ `.cache/`, `projects`, `server/`, `history`)
- Create: `emacs/development/lsp-config.el`, `emacs/development/cmux-config.el`
- Modify: `install.sh` (`--editor`)

**Interfaces:**
- Produces: Emacs server name `cmux-<CMUX_WORKSPACE_ID>` inside cmux, `server` outside; default socket dir. Emacs records nothing else; `bin/e` asks it `(getenv "CMUX_SURFACE_ID")`.

- [ ] `lsp-config.el`: `eglot-ensure` from `prog-mode-hook`, `yaml-ts-mode-hook`, `json-ts-mode-hook` only when `(ignore-errors (eglot--guess-contact))` finds a server; `treesit-auto` with `treesit-auto-install t` and `global-treesit-auto-mode`; `consult-eglot` (`C-c l s`), `consult-imenu` (`C-c l i`), `consult-xref` as `xref-show-xrefs-function` and `xref-show-definitions-function`; `breadcrumb-mode` in eglot buffers; `xterm-mouse-mode` when not graphic; on Emacs < 31 in a TTY, `corfu-terminal-mode`.
- [ ] `python-config.el`: drop the forced `pyright-langserver` entry so eglot's default order picks basedpyright when installed, else pyright.
- [ ] `cmux-config.el`: server name as above, `server-start` unless running; `monet` via `use-package :vc` pinned to the commit the spike used, `monet-mode` on, ediff diff tool, `ediff-window-setup-function` plain.
- [ ] `--editor` in `install.sh`: link `emacs` → `~/.emacs.d` (backup a real dir), link `bin/e` → `~/.local/bin/e`; install servers when missing: `uv tool install basedpyright`; `npm i -g typescript-language-server typescript bash-language-server` (skip each tool that is absent, print a note).
- [ ] Verify headless with the spike project: `emacs --batch -l emacs/init.el` loads without error (with `HOME` pointing at a temp dir linked to `emacs/`, network allowed); then in a scratch Emacs server: definition of `Item` from `service.py` → `models.py:8`, references → 2, hover on `gross` mentions `Decimal`, using basedpyright.
- [ ] Commit: `feat: move the Emacs config into the repo with LSP for every language and monet`

### Task 5: bin/e

**Files:**
- Create: `bin/e`, `tests/test_e.sh`

**Interfaces:**
- Produces: `e [+LINE] PATH | PATH:LINE[:COL] | file://URL[#Lline]`. Env: `E_DRY_RUN=1` prints each planned command (one per line) instead of running it; `EMACSCLIENT` overrides the client binary.
- Routing: extension in `pdf png jpg jpeg gif webp svg html htm mp4 mov` → `open PATH` (Linux: `xdg-open`). Inside cmux (`CMUX_WORKSPACE_ID` set, or `cmux identify --id-format both` gives `.focused.workspace_id`): server `cmux-<ws>` alive → `emacsclient -s cmux-<ws> -n +L:C PATH` then `cmux focus-panel --panel <surface from Emacs>`; not alive → `cmux new-split right --workspace <ws> --command 'emacs -nw +L:C PATH'`. Outside cmux → `emacsclient -t -a '' +L:C PATH`.

- [ ] **Write failing tests** (dry-run, stub `emacsclient` on PATH that succeeds or fails per env): `a.py:10:3` → `+10:3`; `+7 a.py` → `+7:1`; `a.py:12` → `+12:1`; `file:///tmp/x%20y/a.py` → path `/tmp/x y/a.py`; `doc.pdf` → `open`; with ws set and server alive → `emacsclient -s cmux-<ws> -n`; ws set, server dead → `cmux new-split right`; no ws and no cmux → `emacsclient -t`.
- [ ] Run → FAIL. Implement. Run → PASS.
- [ ] Commit: `feat: add e to open path:line in the workspace's Emacs`

### Task 6: macOS and Cursor layers

**Files:**
- Move: `Brewfile*` → `mac/`; `cmux/*` → `mac/cmux/`; `bin/cmux-sleep-sync` → `mac/cmux/`; `shell/macos-sleep.zsh`, `templates/sudoers-pmset-nosleep` → `mac/sleep/`; `cursor/keybindings.json` → `mac/cursor/`; `scripts/gen-keybindings-doc.py` → `mac/cursor/`
- Create: `mac/ghostty/config`, `mac/cursor/KEYBINDINGS.md` (generated)
- Modify: `mac/Brewfile` (drop cursor, iterm2; add `cask "emacs-app"`), `mac/cmux/cmux.json`, `mac/cmux/cmux-sleep-sync` (drop the ccs branch), `mac/sleep/sudoers-pmset-nosleep` (user name rendered at install), `install.sh` (`--mac`, `--cursor`)

- [ ] `mac/cmux/cmux.json` (plain JSON): `app.openSupportedFilesInCmux` false, `app.openMarkdownInCmuxViewer` true, `app.preferredEditor` `$HOME/.local/bin/e`, `shortcuts.bindings.focusHistoryLast` `cmd+'`. `mac/ghostty/config`: `macos-option-as-alt = left`.
- [ ] `--mac`: `brew bundle --file mac/Brewfile --no-upgrade` (README documents `brew bundle --file mac/Brewfile.extras` for the extras); links `mac/cmux/cmux.json` → `~/.config/cmux/cmux.json`, `automations.json` → `~/.cmuxterm/automations.json`, `cmux-sleep-sync` → `~/.local/bin/`, `ghostty/config` → `~/.config/ghostty/config`; sudoers: if `/etc/sudoers.d/pmset-nosleep` is missing, render with `$(id -un)`, `visudo -c -f`, then `sudo install -m 0440 -o root -g wheel` only when interactive (`[ -t 0 ]`), else print the command; print "run `cmux hooks setup`" when cmux exists; `cmux reload-config`.
- [ ] `--cursor`: link `mac/cursor/keybindings.json` into the Cursor User dir.
- [ ] Extend `tests/test_install.sh`: `--mac` with stub `brew`/`cmux`/`sudo` → links exist, `brew bundle` called, sudo not called when stdin is not a TTY.
- [ ] `cmux config doctor` on the new `cmux.json` → no errors. Commit: `feat: add mac and cursor layers`

### Task 7: Remove dead pieces, docs, CI

**Files:**
- Delete: `scripts/` (setup.sh, claude-setup.sh, ohmyzsh-setup.sh, merge-cursor-mcp.py, check-configs.py), `shell/claude-session.zsh`, `bin/update-workspace.py`, `cursor/` (rest), `templates/`, `claude/CLAUDE.md`, `claude/plugins.txt`, `claude/hooks/`, `claude/skills/`, `worktrunk/`, `docs/{claude-code-setup,claude-code-usage,cursor-python-testing-setup,python-dev-tooling-setup,test-navigation}.md`
- Create: `docs/harness.md` (how each piece loads; `egm` optional plugin: `claude plugin marketplace add google/elephant-goldfish-model && claude plugin install egm@egm`; Emacs keys cheat sheet: ⌥⌘arrows, ⌘[, ⌘', `C-c m` monet, `M-.`/`M-?`, `C-c l s/i`)
- Rewrite: `README.md` (~100 lines: what it is, install one-liner, flags, layout, user actions)
- Rewrite: `.github/workflows/ci.yml` (ubuntu: `shellcheck install.sh bin/e mac/cmux/cmux-sleep-sync claude-plugin/plugins/core/hooks/*.sh tests/*.sh`; `jq empty` on every `*.json`; `sh tests/run.sh`)
- Modify: `.gitignore` (drop `cursor/settings.local.json`)

- [ ] `grep -rn -E 'scripts/setup|claude-setup|ccs|update-workspace|check-drift' --exclude-dir=.git --exclude-dir=emacs --exclude-dir=docs/superpowers .` → no hits.
- [ ] `sh tests/run.sh` → PASS. Commit: `chore: remove the old setup scripts and dead config; rewrite README and CI`

### Task 8: Switch this Mac over

- [ ] Fast-forward `main` in `~/dotfiles` to the branch; run `~/dotfiles/install.sh --all` (Emacs: move `elpa/`, `eln-cache/`, `tree-sitter/` from the backup of `~/.emacs.d` into `~/dotfiles/emacs/` first, so packages are not re-downloaded).
- [ ] `install.sh --check` → exit 0. `claude plugin list` → `core@dotfiles`, `cmux@dotfiles` enabled. `ls -la ~/.claude/skills` → only `synced/` and non-repo items left. `cmux config doctor` clean.
- [ ] New `claude -p` in a temp Python project: "list your skills" includes `core:karpathy-guidelines`, `cmux:link-sessions`; editing a bad `.py` triggers python-check feedback.
- [ ] Spike cleanup: kill the spike Emacs server, remove the spike `cmux.json` backup only after the linked repo `cmux.json` is live; leave the user's panes open.
- [ ] Ask the user to: ⌘-click a `path:line`, run `/ide` in a Claude pane next to Emacs, try ⌘'. Record results in `docs/harness.md` if anything differs.
