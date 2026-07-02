# Git Squash Workflow

## Squash discipline

- Use the **smallest reliable model**; squashing is housekeeping.
- Group agent work into clean, reviewable commits as part of the closed loop.
- One logical change set per squash unless the user asked otherwise.

### 1. Establish context

From the workspace or active worktree root:

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git log --oneline -10
```

Optional:

```bash
git worktree list
git rev-parse --abbrev-ref @{upstream} 2>/dev/null || echo "no-upstream"
```

| Check | Action |
|-------|--------|
| Detached HEAD | Stop; ask which branch. |
| Dirty working tree | Stop; list uncommitted paths. Do not squash until the tree is clean or the user asks to stash first. |
| On integration branch (`main` / `master` / default) | Stop unless user explicitly requested squashing that branch. |

### 2. Resolve `<base>` (integration branch)

Same rules as `/git-sync`:

1. `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null` → strip `refs/remotes/origin/`
2. Else `main` or `master` (try `origin/main`, `origin/master`, then local)
3. If unclear, ask the user

Fetch so merge-base is current:

```bash
git fetch origin <base>
```

### 3. Find commits to squash

```bash
git merge-base <base> HEAD
git rev-list --count <merge-base>..HEAD
git log --oneline <merge-base>..HEAD
```

| Check | Action |
|-------|--------|
| Count is `0` | Report: no commits beyond `<base>`; nothing to squash. |
| Count is `1` | Report: already a single commit on this branch; skip squash. |
| Count is `2+` | Proceed. |

Record `<merge-base>` for the reset step.

### 4. Upstream / push history warning

Before rewriting:

```bash
git rev-parse --abbrev-ref @{upstream} 2>/dev/null || echo "no-upstream"
```

| Situation | Action |
|-----------|--------|
| No upstream | Safe for squash then first `/git-push`. |
| Ahead only (`[ahead N]`) and user has **not** pushed these commits | Proceed; note they should `/git-push` after squash. |
| Upstream exists and remote already has the commits being squashed | Warn: after squash, a normal push will be rejected; user must explicitly request force-push when running `/git-push`. Still squash if user invoked this skill. |
| Behind or diverged | Stop; explain. Suggest `/git-sync` or reconcile first — do not squash until clarified. |

### 5. Draft the squash commit message

- Read `git log <merge-base>..HEAD --reverse --format=%s%n%b`.
- Propose one imperative subject (and optional body) that summarizes **why**, not every intermediate subject line.
- If the user gave a message in the request, use it.
- Show the proposed message when commits are heterogeneous or the squash spans many commits.

### 6. Squash (soft reset + single commit)

**Do not** use `git rebase -i`.

```bash
git reset --soft <merge-base>
```

Working tree and index now contain the combined diff. Verify:

```bash
git status -sb
git diff --cached --stat
```

Create the single commit (hooks run as usual).

**Bash:**

```bash
git commit -m "$(cat <<'EOF'
Subject: imperative summary of the whole branch change.

Optional body: rationale, breaking notes, ticket refs.

EOF
)"
```

**PowerShell:**

```powershell
git commit -m @"
Subject: imperative summary of the whole branch change.

Optional body: rationale, breaking notes, ticket refs.

"@
```

### 7. Verify

```bash
git status -sb
git log --oneline -5
git rev-list --count <merge-base>..HEAD
```

Confirm count is `1` and the tree is clean (or only intentional unstaged files).

Combine every commit on the **current branch** since it diverged from the integration branch (`main`, `master`, etc.) into **one** new commit. Intended to run **before** `/git-push` on a feature branch that has never been pushed, or when the user accepts rewriting published history and will force-push separately.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Squash `merge-base..HEAD` into one commit via `reset --soft` + `commit` | Push, force-push, open PR |
| Draft squash message from existing commit subjects/bodies | Interactive rebase (`git rebase -i`) |
| Warn when upstream already has multiple commits | Auto squash on `main` / `master` |
| Remind to run `/git-push` after squash when appropriate | `git commit --amend` only |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** skip hooks (`--no-verify`, `--no-gpg-sign`, etc.) unless the user **explicitly** requests it.
- **Never** run `git push`, `git push --force`, `-f`, or `--force-with-lease` from this skill.
- **Never** use interactive rebase (`git rebase -i`); use **soft reset** only (non-interactive).
- **Never** run `reset --hard` or discard uncommitted work.
- **Do not squash** unless the user invoked this skill or **explicitly** asked to squash in the same message.
- **Do not squash** `main`, `master`, or the repo’s default integration branch unless the user **explicitly** names that branch and accepts rewriting shared history.
- If `@{upstream}` exists and the branch is **not** simply ahead (e.g. `[ahead N, behind M]`, or remote already has the old commits), **stop** after squash is done, explain that push will rewrite remote history, and say force-push is only available via an **explicit** user request handled by `/git-push` — do not force-push here.

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| Hook failed on squash commit | Show output; fix; create a **new** commit after `reset --soft` (do not amend unless user explicitly asked and amend rules from `/git-commit` apply). |
| Wrong files in squash | Stop; show `git diff --cached`. User may abort with `git reset --hard ORIG_HEAD` only if they **explicitly** ask to undo the squash attempt. |
| Empty squash | Should not happen if count was ≥ 2; report and investigate. |

## What to return

- Branch name
- Integration branch and merge-base (short hash)
- Number of commits squashed
- New commit hash and subject
- Whether upstream exists and if `/git-push` will need a normal push or explicit force-push
- Next step: run `/git-push` when ready (after squash on an unpushed branch)

## Relation to other skills

| Order | Skill |
|-------|--------|
| 1 | `/git-squash` — one local commit on the feature branch |
| 2 | `/git-push` — publish (first push, or force-push only if user explicitly requested elsewhere) |
| Optional | `/git-pr` — open PR after push |

Do not push from this skill.

## Harness (Cursor)

Portable steps use `git` only. If `git fetch` in step 2 fails with sandbox errors, retry **Shell** with `required_permissions` including `network`. See [adapters/cursor.md](../../../adapters/cursor.md).
