# cmux issues to raise upstream

Problems these dotfiles hit with cmux, kept so they can be raised with the cmux
maintainers (GitHub: `manaflow-ai/cmux` issues, or the community channel) and
removed from here once fixed. We stay on the latest cmux (decision 2026-12-17);
each entry says what the dotfiles do meanwhile.

**Adding an entry:** copy the template at the end. Write down only what was seen
(commands, output, version), and mark guesses as guesses. Before raising one,
check it against the newest cmux: run its "Fixed when" step.

**Status:** `open` (not raised yet) → `raised <link>` → `fixed in <version>`
(then remove the workaround and the entry) or `won't fix` (keep the workaround).

| # | Problem | Status |
|---|---|---|
| 1 | Updated itself from 0.65 to 2.0 without asking | open |
| 2 | ⌘-click on a file path cannot open a terminal editor | open (app wrapper restores it without the line) |
| 3 | Settings cannot be kept in dotfiles | open |
| 4 | No automation event for "agent started working"; automations file gone | open |
| 5 | 1.x CLI commands and workspace ids removed without aliases | open |
| 6 | No "focus last pane" action | open: `focusHistoryLast` exists, pane toggling unconfirmed |
| 7 | Option as Meta: left/right not selectable (needs checking) | open |
| 8 | A file page does not reload when its file changes; no reload command for it | open |

---

## 1. Updated itself from 0.65 to 2.0 without asking

- **When:** 2026-12-16, during a working session.
- **Version:** 0.65.2.2 (installed by the Homebrew cask) → 2.0.0, build 117
  (`edc33293`).
- **What:** the app's built-in updater (`updates.automatic`, build default
  `download`) installed 2.0.0, a major version with breaking changes (entries
  2 to 6), while the app was in use. On 2026-12-17 the GitHub releases page has
  no 2.0.0 release: the newest stable release there is still v0.65.2.2, so
  there were no release notes or migration notes to read.
- **Why it matters:** every script and config that used cmux 1.x stopped
  working at the same moment, with no warning and no way back except a manual
  downgrade.
- **Workaround:** none; we follow the latest version. To control the timing,
  set `updates.automatic` to "notify" in Settings.
- **Ask for:**
  - ask before installing a new major version;
  - link to release notes that list the breaking changes and how to migrate;
  - publish the release on GitHub before the updater serves it.
- **Fixed when:** a major update shows a prompt with a link to migration notes.

## 2. ⌘-click on a file path cannot open a terminal editor

- **When:** 2026-12-16 (worked in 0.65 that morning, broken after the update).
- **Version:** 2.0.0 (117).
- **What:**
  - **0.65:** with `app.openSupportedFilesInCmux: false`, ⌘-click on a path ran
    the command in `app.preferredEditor`. Our wrapper `e` then opened the file
    at the line in terminal Emacs in a cmux split. Tried live in the 2026-12-16
    spike.
  - **2.0:** `files.textEditor` is "an app name, bundle ID or app path", and
    `editor.default` is a list of GUI editors (VS Code, Cursor, …). No setting
    runs a command, and none passes the line and column. Both settings are
    `userOnly`, so an agent cannot set them either.
- **Why it matters:** the main code-reading flow is to click a `path:line` in
  Claude's output and land on that line in Emacs, next to Claude. Now that
  takes typing `e path:line` instead.
- **Seen again 2026-12-18, 2.0.0 (117):** ⌘-click on a file opens it in
  cmux's own file page (`layout.linkPlacement`, default `split-right`). Only
  the link menu's "Open in Text Editor" (on cmux pages and chat links; a
  terminal's right-click menu has no such item), chat citations
  (`agentPane.links.openCitationsInEditor`) and `cmux file open --where
  editor` use `files.textEditor` (Settings → Code Editor → External Editor →
  Text editor), and they pass a line only to VS Code, Cursor, Windsurf and
  Zed (the `file open` help says so).
  `terminal.linkOpener` takes `command:<cmd>`, but only for URLs that
  programs open (`BROWSER`, `open URL`), not for clicks.
- **Workaround:**
  - `bin/e` (`e path:line[:col]`). `AGENTS.md` tells agents to run it when
    asked to show code.
  - `install.sh --editor` builds `~/Applications/Emacs in cmux.app`, an
    AppleScript droplet that runs `E_WORKSPACE=focused E_FOCUS=1 e FILE`.
    With `files.textEditor` set to `Emacs in cmux.app` (by the user;
    see `docs/harness.md`), `cmux file open --where editor` opens the file
    in the focused workspace's Emacs split, at the top of the file (seen
    2026-12-18). "Open in Text Editor" and citations use the same action.
- **Ask for:** an editor setting that runs a command with placeholders, for
  example:

  ```json
  "files.textEditorCommand": ["~/.local/bin/e", "{file}:{line}:{column}"]
  ```

  Or let `terminal.linkOpener` run a command. Either way, pass the line and
  column from `path:line:col` links.
- **Fixed when:** ⌘-click on `README.md:10` in a terminal pane runs the command
  with `README.md:10`.

## 3. Settings cannot be kept in dotfiles

- **When:** 2026-12-16.
- **Version:** 2.0.0 (117).
- **What:**
  - **0.65:** read `~/.config/cmux/cmux.json`. The user owned it, it could be a
    symlink into this repo, and `cmux config doctor` checked it.
  - **2.0:** reads `~/.config/cmux-next/cmux-next.json` and ignores the 1.x
    file. It did not import the 1.x settings.
  - The app itself writes `cmux-next.json`: it keeps a lock file next to it,
    and a "stored defaults" pass rewrote it, leaving
    `cmux-next.json.defaults-forgotten.json` and `.defaults-restored.json`
    beside it.
  - Several keys are `userOnly`.
  - `cmux config doctor` is gone: it prints `usage: cmux config <action>`.
- **Why it matters:**
  - a new machine (the work laptop) cannot get its cmux setup from this repo;
    every setting must be set again by hand in Settings;
  - a symlinked file that the app rewrites would leave app-written changes as
    uncommitted repo changes.
- **Workaround:** these dotfiles write no cmux settings (Task 6 ruling,
  2026-12-16).
- **Ask for:**
  - a user-owned layer that the app reads but never writes, for example
    `~/.config/cmux-next/user.json` or a `cmux-next.d/` folder. The app should
    show where each value comes from, as `settings get` already reports
    `file_value` and `managed`;
  - a one-time import of `~/.config/cmux/cmux.json`;
  - a validator to replace `config doctor`.
- **Fixed when:** a file linked from this repo sets `appearance.background`, and
  the app leaves the file unchanged after a change in Settings.

## 4. No automation event for "agent started working"; automations file gone

- **When:** 2026-12-16.
- **Version:** 2.0.0 (117).
- **What:**
  - **0.65:** `~/.cmuxterm/automations.json` held rules on
    `program_status.changed`, `agent.hook.UserPromptSubmit`, `agent.hook.Stop`,
    `agent.hook.SessionEnd` and `*.closed`. Each rule ran `cmux-sleep-sync`,
    which kept the Mac awake (lid closed) while any agent was working. The old
    file is still in git history: `cmux/automations.json` before the
    restructure.
  - **2.0:** automations are made with `cmux automation create` and stored by
    the app, so there is no file to version. `--when` accepts only `agent-idle`,
    `agent-needs-input` and `pr-opened` (`cmux automation events`). There is no
    event for an agent that starts working, nor for a closed terminal or pane.
- **Why it matters:** cmux can no longer drive keep-awake. It now runs from
  Claude Code hooks, so a Codex (or other) agent working in cmux does not keep
  the Mac awake.
- **Workaround:**
  - the cmux plugin's `UserPromptSubmit`, `Stop` and `SessionEnd` hooks run
    `cmux-sleep-sync`
    (`claude-plugin/plugins/cmux/hooks/keep-awake.sh`);
  - `cmux-sleep-sync` counts `cmux agent list --all-sessions --json` entries
    whose status is `working` (`mac/cmux/cmux-sleep-sync`). Inside an agent
    session (Chief, acpmux) cmux refuses `--all-sessions` ("agent caller"), so
    the script falls back to the plain `cmux agent list --json`, which shows
    only that daemon's agents. Until 2026-12-17 the refusal killed the script
    silently, so keep-awake did nothing after the 2.0 update.
- **Ask for:**
  - an `agent-working` (or `agent-status-changed`) event and a
    `terminal-closed` event;
  - a file format for automations, so they can be versioned;
  - or a built-in "keep the Mac awake while agents work" setting, which would
    make this whole workaround unneeded.
- **Fixed when:** `cmux automation events` lists an event that fires when an
  agent starts a turn.

## 5. 1.x CLI commands and workspace ids removed without aliases

- **When:** 2026-12-16.
- **Version:** 2.0.0 (117).
- **What:**

  | 1.x | 2.0 |
  |---|---|
  | `cmux new-split right --command …` | `cmux pane current split --right -- ARGV`. The old form exits 2; its error message names the new one. |
  | `cmux focus-panel --panel ID` | `cmux tab ID focus`. The old form exits 2 ("unknown resource scope"). |
  | `cmux config doctor` | gone |
  | `cmux identify --id-format both` | still runs |
  | workspace UUID (`CMUX_WORKSPACE_ID`) | `ws_…` ids |

  `CMUX_WORKSPACE_ID` is still exported, with the old UUID, but
  `cmux --json identify` never shows that UUID. No environment variable holds
  the `ws_…` id: `CMUX_TUI_TERMINAL_ID` and `CMUX_TUI_SESSION_ID` exist, but
  there is no workspace one.
- **Why it matters:**
  - every 1.x script broke at once;
  - a script must call the CLI to learn its own workspace;
  - the exported UUID looks usable but matches nothing in 2.0.
- **Workaround:** `bin/e` and `emacs/development/cmux-config.el` read
  `caller.workspace` from `cmux --json identify` and fall back to
  `CMUX_WORKSPACE_ID`.
- **Ask for:**
  - keep the 1.x commands as aliases that print a deprecation warning for a
    release or two;
  - export the `ws_…` id (for example `CMUX_TUI_WORKSPACE_ID`), or accept the
    UUID as a selector.
- **Fixed when:** a new terminal has the `ws_…` workspace id in its
  environment.

## 6. No "focus last pane" action

- **Seen again 2026-12-18, 2.0.0 (117):** `cmux action list` has
  `focusHistoryLast` ("Go to Last Location", unbound by default). Bound to ⌘'
  live with `cmux settings set shortcuts.bindings.focusHistoryLast "cmd+'"`
  (a cmux setting, so not kept in dotfiles; see entry 3). But
  `cmux action run focusHistoryLast` after focusing the Claude pane, then the
  Emacs pane, left focus on Emacs: either focus changes made from the CLI are
  not history, or it does not go back to panes. ⌘' itself is not tried yet
  (Computer Use refuses ⌘' on the Polish keyboard layout).
- **Check:** click the Claude pane, click the Emacs pane, press ⌘'. Focus
  back on Claude means fixed; then remove this entry.

## 7. Option as Meta: left/right not selectable (needs checking)

- **When:** 2026-12-16 (from the cmux docs; not yet tried on screen).
- **Version:** 2.0.0 (117).
- **What:** cmux-tui terminals have their own boolean
  `keys.macos_option_as_alt` in `cmux-tui.json`. Ghostty's
  `macos-option-as-alt` also accepts `left` or `right`. cmux 2 says it loads
  `~/.config/ghostty` first, but whether that setting reaches cmux-tui panes
  is not known.
- **Why it matters:** Emacs needs Meta (`M-x`, `M-.`). If both Option keys
  become Meta, Option can no longer type accented letters (for example the
  Polish ą, ę, ś) in terminal panes.
- **Workaround:** `mac/ghostty/config` sets `macos-option-as-alt = left`.
  `ESC x` always works in place of `M-x`.
- **Check first:** in Emacs in a cmux pane, press left-Option x (expect `M-x`),
  then right-Option a (expect an accented letter, not `M-a`). Raise this only
  if one of them fails.
- **Ask for:** `keys.macos_option_as_alt` should accept `left` and `right`, as
  Ghostty's setting does.

## 8. A file page does not reload when its file changes

- **When:** 2026-12-18.
- **Version:** 2.0.0 (117).
- **What:** `cmux file open --path F.md --target PANE --where tab` shows F.md
  rendered. After F.md changes (append, or an atomic rename like an editor's
  save) the page still shows the old text, also after 4 s. Opening F.md again
  into the same pane reuses that page without reading the file again.
  `cmux action run reloadTab --target TAB` answers "terminal tabs cannot
  reload" (it acts on another tab), `cmux browser TAB reload` says it is not a
  browser tab, and `markdownReload` is "not available in the current context".
- **Why it matters:** a Markdown or HTML preview next to an editor cannot
  follow the edits.
- **Workaround:** `bin/cmux-preview --refresh` (run by Emacs after each save)
  closes the page and opens a fresh one, holding the pane open with a
  temporary terminal tab meanwhile.
- **Ask for:** file pages that reload when their file changes, or a
  `cmux tab TAB reload` that works on them.
- **Fixed when:** a page opened with `cmux file open` shows a line appended to
  its file within a second.

---

## Template

```markdown
## N. <one-line problem>

- **When:** YYYY-MM-DD.
- **Version:** cmux x.y.z (build).
- **What:** what was done, what happened, what was expected (exact commands
  and output).
- **Why it matters:** the workflow it breaks.
- **Workaround:** what the dotfiles do meanwhile (file paths).
- **Ask for:** the smallest upstream change that would fix it.
- **Fixed when:** one check that shows the fix, to run on each new version.
```
