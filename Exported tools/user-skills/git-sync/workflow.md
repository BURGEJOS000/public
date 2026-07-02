# Git Sync — Workflow

## Sync discipline

- Use the **smallest reliable model**; sync/rebase is housekeeping.
- Prefer this skill over re-prompting sync steps in chat.
- Never force-push without explicit user request.

### 1. Establish context

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git remote -v
```

Optional:

```bash
git worktree list
```

| Check | Action |
|-------|--------|
| Detached HEAD | Stop; ask which branch. |
| Dirty working tree | Stop; list uncommitted paths. Offer stash only if user wants — do not stash silently. |
| Already on `<base>` | Fetch and fast-forward only: `git pull origin <base>` (no rebase onto self). |

### 2. Resolve `<base>` (integration branch)

1. `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null` → strip `refs/remotes/origin/`
2. Else `origin/main` or `origin/master`
3. Else local `main` or `master`
4. If unclear, ask the user

### 3. Fetch

```bash
git fetch origin <base>
```

### 4. Choose rebase vs merge

| User said | Action |
|-----------|--------|
| “merge”, “merge main” | `git merge origin/<base>` |
| “rebase”, “rebase onto main”, or unspecified on a **feature branch** | `git rebase origin/<base>` |
| On shared/long-lived branch and unclear | Ask; default to **merge** if rebase could rewrite published history |

**Rebase (typical feature branch):**

```bash
git rebase origin/<base>
```

**Merge:**

```bash
git merge origin/<base>
```

### 5. Verify

```bash
git status -sb
git log --oneline -5
git merge-base <base> HEAD
```

Confirm HEAD includes the latest `origin/<base>` (no longer behind on the integration ref).

Bring the **current branch** up to date with the integration branch (typically `main` or `master`) via `fetch` and **rebase** or **merge**.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| `git fetch` + rebase or merge onto `origin/<base>` | Force-push, `reset --hard`, `clean` |
| Stop on conflicts with clear next steps | Auto-resolving conflicts without user direction |
| Feature branch sync before PR | Syncing someone else's checked-out branch in another worktree without confirmation |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** `git push --force`, `-f`, or `--force-with-lease` unless the user **explicitly** asked.
- Warn before any force-push to `main` or `master`.
- **Never** skip hooks.
- **Never** discard uncommitted work (`reset --hard`, `checkout --` en masse). If the tree is dirty, stop or stash only if the user asks to stash.
- **Do not sync** unless the user invoked this skill or **explicitly** asked to sync/rebase/merge with the base branch in the same message.

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| Rebase/merge conflicts | Stop; list conflicted files; show `git status`. Do not force-push. User resolves, then `git rebase --continue` or completes merge commit. |
| Branch published and rebase rewrote history | Explain upstream may need force-push; **do not** force-push unless explicitly requested. |
| Already up to date | Report; no action needed. |
| Diverged from remote tracking branch | Explain `[ahead, behind]`; suggest push, pull, or sync strategy — do not auto force-push. |

## What to return

- Base branch synced from (`origin/<base>`)
- Method used (rebase or merge)
- New commits brought in (count or short log)
- Whether the branch is ahead of its remote (user may need `/git-push`)
- Any conflicts or warnings

After sync on a rebased published branch, remind the user that push may require their explicit force-push request; do not do it from this skill.

## Harness (Cursor)

Portable steps use `git` only. If `git fetch` fails with sandbox or permission errors, retry **Shell** with `required_permissions` including `network` (and `git_write` when needed). See [adapters/cursor.md](../../../adapters/cursor.md).
