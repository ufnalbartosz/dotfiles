---
name: rewriting-git-history
description: Use when renaming/rewording commit messages, squashing fixups into their origin commits, reordering commits, or otherwise rewriting git history that will be force-pushed — especially when authorship/dates/content must be provably unchanged
---

# Rewriting Git History

## Overview

Rewriting commit history (renaming messages, fixup-squashing, reordering, replacing a branch's history) is high blast-radius: every operation can silently corrupt content, dates, or authorship, and force-pushing bakes the corruption in. The core discipline is **verify, don't assume** — confirm content/identity/dates before and after every rewrite, never take "the log looks right" as proof.

## When to Use

- Asked to rename/clean up commit messages across a branch
- Asked to "fixup" a bug into the commit that introduced it
- Asked to reorder commits, replace one branch's history with another, or fix a branch's ancestry
- Any time you're about to `git push --force` history you just rewrote

## Quick Reference

| Situation | Mechanism | Verify with |
|---|---|---|
| Rename messages only | `git filter-branch --msg-filter` with a `case "$GIT_COMMIT" in <hash>*) ... ;; esac` | `git diff <old_tip> <new_tip>` empty |
| Treating branch A as superset/replacement of branch B | — | `git diff A B` (full tree, not `--stat`), even if `git log` looks aligned commit-for-commit |
| Branch built as disconnected duplicate history | `git branch -f <branch> <target>`, then cherry-pick/rebase only the genuinely new commits on top | `git merge-base --is-ancestor <target> <branch>` |
| Fold a bug fix into the commit that introduced it | `git commit --fixup=<origin-hash> -- <file>` (not a new catch-all commit) | origin hash found via `git log -S "<exact string>" -- <file>` |
| Actually apply fixups | `git rebase -i --autosquash` (`GIT_SEQUENCE_EDITOR=true` for non-interactive) | — |
| Reorder one commit | custom `GIT_SEQUENCE_EDITOR` script + `GIT_EDITOR=true` | `git diff <old_tip> <new_tip>` empty |
| Push the result | `git push --force-with-lease` (never bare `--force`) | confirm with user first |

## No Conventional-Commit Prefixes When Rewriting Old History

If the project predates the `feat:`/`fix:`/`chore:` convention, don't retroactively impose it — that's anachronistic. Read each commit's actual diff (`git show`) before writing its new message; never rename from the old message text alone. Match the repo's existing plain-imperative-mood style.

## Never Assume Matching Messages Mean Matching Content

Two branches can have commit-for-commit identical messages while one contains real fixes the other doesn't. Before treating any branch as a drop-in replacement or superset of another — even when `git log` looks perfectly aligned — run a full tree diff (`git diff branchA branchB`, not `--stat`). Confirm with the user before `git reset --hard` or force-pushing a shared branch on the strength of that diff.

## Identity and Date Drift: Verify, Don't Reflexively "Fix"

Two distinct, ordinary git behaviors get mistaken for exotic bugs:

1. **A `Co-Authored-By: Claude <noreply@anthropic.com>` trailer in a commit's message body** (from an earlier Claude-authored commit) shows up on GitHub as an "and claude" co-author badge. It's just message text — rewriting the message via `--msg-filter` naturally removes it. Don't assume a hidden identity override is involved.
2. **`git rebase` and `git cherry-pick` reset the committer date to "now"** while preserving the author date — this is standard git replay behavior, not tool-specific. `git filter-branch --msg-filter` alone does **not** touch either date. A rebase only re-stamps the commits it actually replays (from the rebase point to the tip) — commits before that point are untouched; a `--root` rebase replays *every* commit because its replay range starts at the root.

Check before assuming drift happened: `git log --format='%an <%ae> %ad | %cn <%ce> %cd'`. If committer identity/date genuinely drifted after a rebase/cherry-pick/autosquash, fix with:
```
git filter-branch --env-filter 'export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"; export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"; export GIT_COMMITTER_DATE="$GIT_AUTHOR_DATE"'
```
or inline per-commit: `GIT_COMMITTER_DATE=... git cherry-pick <hash>`. Re-run after every subsequent `--root` rebase — it re-touches all commits again.

## Giving a Branch Proper Ancestry

If a "feature branch" is actually an independent root-to-tip history that happens to duplicate master's content plus one new commit (no common ancestor via `git merge-base`), don't leave it disconnected: `git branch -f <branch> master`, then cherry-pick only the genuinely new commit(s) on top. Verify with `git merge-base --is-ancestor master <branch>`.
- Gotcha: `git branch -f` fails on the branch currently checked out in the worktree — checkout elsewhere first, force-move, then check it back out.
- If the branch is now exactly `master + 1 commit`, prefer `git merge --ff-only` over cherry-pick when merging it back, to avoid creating a duplicate commit hash.

## Real Fixup Means `--fixup=<hash>`, Not a New Commit

"Fixup" (as opposed to just "fix") means targeting the exact historical commit that introduced the bug — never one new catch-all commit.
1. Find the origin commit: `git log -S "<exact buggy string>" -- <file>`.
2. `git commit --fixup=<origin-hash> -- <file>`.
3. One fixup commit per (origin-commit, file) pair — bundle multiple fixes into one fixup commit only when they share both the same file *and* the same origin commit.
4. Leave the actual `git rebase -i --autosquash` for whoever asked, unless they explicitly say to squash and push — squashing is a separate, deliberate step.
5. Only fixup bugs you can verify — from the diff itself, or from an authoritative external source (e.g. fetch the actual library/tool source or docs) if the bug depends on external behavior. A suspected bug that turns out to be fine on inspection isn't worth a fixup; don't guess-fix data or logic you can't confirm (e.g. leave an unverifiable data-correctness issue in dead code as a note, not a commit).

## Reordering Without Breaking Chronology

`git rebase -i --root` (or any `--root` rebase) replays every commit, changing all hashes and re-stamping all committer dates — always re-run the identity/date check above afterward.
To reorder one commit non-interactively: drive the rebase with a `GIT_SEQUENCE_EDITOR` script that edits the todo file (its path is `sys.argv[1]`), removing the target commit's `pick` line and reinserting it after the correct anchor line. Combine with `GIT_EDITOR=true` to suppress editor prompts. Verify `git diff <old_tip> <new_tip>` is empty afterward — reordering must never change file content.

## General Discipline

- Confirm with the user before every force-push, and again before any `git reset --hard` on a branch about to be pushed.
- `git push --force-with-lease`, never bare `--force`.
- After any rewrite: empty content diff against the pre-rewrite tip is the proof the rewrite did what it claimed — check it before pushing, not after.
- When the eventual target is a protected/shared branch (e.g. `master`), stage the rewrite on a new branch (e.g. `develop`) and push that first. Replace the protected branch only after it's been reviewed, using the same full-tree-diff check as any other "is this a safe superset" comparison.

## Common Mistakes

| Mistake | Fix |
|---|---|
| Assuming identical `git log` messages mean identical trees | Full `git diff branchA branchB` before replacing/resetting |
| Treating "fixup" as "make one fix commit" | `git commit --fixup=<origin-hash>` per bug, found via `git log -S` |
| Reflexively running an env-filter identity fix after every rewrite | Check `%an/%ae/%ad` vs `%cn/%ce/%cd` first — `--msg-filter`-only rewrites don't drift |
| Force-moving the currently checked-out branch | Checkout elsewhere first, then `git branch -f` |
| Cherry-picking a commit onto a branch that's already `master + 1` | `git merge --ff-only` instead, to avoid a duplicate hash |
| Bare `git push --force` | `--force-with-lease` |
