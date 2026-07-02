# Git Push Workflow

## Push discipline

- Use the **smallest reliable model**; pushing is procedural.
- Part of the closed loop after local verification and commit.
- Never force-push to main/master without explicit user request and warning.

### 1. Establish context

Run from the workspace root (or the worktree path the user is working in):

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git remote -v
```

If the user might be in a worktree, list worktrees and confirm the active one matches the intended branch:

```bash
git worktree list
```

Use the directory where the target branch is checked out. Each worktree has its own branch; push from that worktree’s toplevel.

### 2. Pre-push checks

| Check | Command / action |
|-------|------------------|
| Detached HEAD | If `git branch --show-current` is empty, stop and ask which branch to push. |
| No remote | If `origin` (or the repo’s default remote) is missing, stop and report; do not add remotes unless the user asks. |
| Nothing to push | If status shows no ahead commits vs upstream, report “already up to date” and skip push. |
| No upstream yet | If `@{upstream}` is unset, use first-push command below. |
| Diverged | If status shows `[ahead N, behind M]`, stop and explain; suggest pull/rebase only if the user wants to reconcile—do not auto-pull unless they ask. |
| Uncommitted changes | Note dirty working tree; still push **committed** work unless the user only wanted to push after committing. |
| Multiple local commits, clean history desired | If the branch is **ahead** with several unpushed commits and the user wanted one commit on the remote, suggest running **`/git-squash`** first, then push. Do not squash automatically from this skill. |
| Squash already rewrote unpublished history | After `/git-squash`, a first push is a normal fast-forward; if the branch was **already pushed** before squash, push will be rejected — explain and require an **explicit** force-push request (warn on `main` / `master`). |

Upstream probe:

```bash
git rev-parse --abbrev-ref @{upstream} 2>/dev/null || echo "no-upstream"
```

### 3. Push

**Default remote:** `origin`. Use another remote only if the branch already tracks it or the user named one.

**First push** (no upstream):

```bash
git push -u origin HEAD
```

**Later pushes** (upstream set):

```bash
git push
```

Use `HEAD` (not a hard-coded branch name) so the current branch is what gets pushed.

### 4. Verify

```bash
git status -sb
```

Confirm the branch is in sync with `origin/<branch>` (or the tracking remote). Report the remote URL and branch name pushed.

Push the branch checked out in the **current working directory** (repo root or linked worktree) to the remote.

## Safety (non-negotiable)

- **Never** run `git push --force`, `-f`, or `--force-with-lease` unless the user **explicitly** asked to force-push in this request.
- If force-push to `main` or `master` is requested, **warn** before proceeding.
- **Never** update git config (`git config`, global/local includes).
- **Never** skip hooks on push (`--no-verify` is not applicable to push; do not use other destructive git commands here).

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| Rejected (non-fast-forward) | Explain divergence; offer `git pull --rebase` or merge only if the user requests—do not force-push. |
| Auth / permission denied | Report clearly; user must fix credentials or access. |
| No upstream / wrong remote | Show `git remote -v` and current tracking; ask before changing remotes. |

## What to return

After a successful push, briefly state:

- Branch name
- Remote and ref (e.g. `origin/feature/foo`)
- Whether upstream was newly set (`-u`)
- Any warnings (dirty tree, worktree used)

Do not push unless the user invoked this skill or explicitly asked to push in the same message.

**Typical feature-branch flow:** `/git-squash` (optional, one commit) → `/git-push`.

## Harness (Cursor)

Portable steps use `git` only. If push fails with sandbox or permission errors, retry **Shell** with `required_permissions` including `network` and `git_write` when needed. See [adapters/cursor.md](../../../adapters/cursor.md).
