---
name: dotfiles
description: Use when live machine config (Claude Code settings, plugins, links, ~/.zshrc, cmux or Emacs config) may have diverged from the dotfiles repo — after changing settings live, when the user asks to sync or reconcile dotfiles, or as a periodic checkup.
---

# Dotfiles

Keep the dotfiles repo the single source of truth for what it manages. `install.sh --check` does the mechanical comparison; your job is deciding the direction of each fix and committing.

## Workflow

1. Find the repo: `readlink ~/.claude/CLAUDE.md` points at `<repo>/AGENTS.md`.
2. Run `<repo>/install.sh --check`. Without flags it checks the layers the last install used (kept in `~/.config/dotfiles/install-flags`). Exit 0 means in sync: say so and stop.
3. Each `would …` line is one drift item. Pick a direction:
   - **A live change the user made on purpose** (a new setting value, an edited skill copy): bring it into the repo file (`claude/settings.json` holds only the keys the repo owns), commit, re-run.
   - **Repo state missing live** (a link gone, a key not merged): run `<repo>/install.sh`. It reuses the last layers and backs up any real file it replaces as `<path>.bak-<timestamp>`.
   - **A value that belongs to this machine only** (model, effort, plan-specific keys): leave it live; it should not be an owned key. If it is, remove it from `claude/settings.json`.
4. One logical change per commit (`feat:` / `fix:` / `chore:`). Do not push unless asked.
5. Re-run `--check` until it exits 0.

## Gotchas

- Never commit secrets. Tokens stay out of `settings.json` and `~/.zshrc` exports.
- `~/.claude/settings.json` is shared with Claude Code and cmux (cmux adds its own hooks). Only the keys in the repo's `claude/settings.json` are owned; everything else is left alone. `--check` names the keys that would change, never their values.
- Skills and hooks come from the `dotfiles` plugin marketplace (`<repo>/claude-plugin`). After editing one, run `<repo>/install.sh` (it runs `claude plugin update`), then start a new session.
