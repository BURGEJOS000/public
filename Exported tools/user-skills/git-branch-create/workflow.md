# Git Branch Create — Workflow

Create a **new local branch** for a given ticket identifier, based on the latest **`origin/<base>`**, and check it out in the current working directory (repo root or worktree).
## Branch discipline

- Create branches for **bounded, isolated work** tied to a ticket id.
- Use a **fast / cheap model**; branch creation is procedural.
- For parallel work while mid-PR, prefer `/git-worktree-create` over switching branches in place.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Derive branch name from ticket id (+ optional slug from user or issue title) | Push the new branch (use `/git-push`) |
| `git fetch` + `git switch -c` / `git checkout -b` from `origin/<base>` | Commit, PR, sync/rebase |
| Detect existing local/remote branch with the same name | Delete or rename branches |
| Optional `gh issue view` for GitHub issue titles | Creating scratch files (use `/scratch`) |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** `git push --force`, `-f`, or `--force-with-lease` unless the user **explicitly** asked.
- **Never** skip hooks.
- **Never** discard uncommitted work (`reset --hard`, `checkout --` en masse). If the working tree is dirty, **stop**; list affected paths. Stash only if the user explicitly asks.
- **Do not** create or switch branches unless the user invoked this skill or **explicitly** asked to create a branch for a ticket in the same message.
- If the target branch name already exists locally or on `origin`, **stop** and report; do not check out a different branch silently. Offer to check out the existing branch only if the user confirms.

## Workflow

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
git branch -a --format='%(refname:short)' | head -30
```

| Check | Action |
|-------|--------|
| Not a git repo | Stop; report. |
| Dirty working tree | Stop; list uncommitted paths. Do not stash unless the user asks. |

### 2. Resolve the ticket identifier

The user must supply a **ticket id** in the invocation or same message. Examples:

| Form | Example |
|------|---------|
| Jira | `PROJ-123`, `jira:PROJ-123` |
| GitHub | `#42`, `GH-42`, `github:owner/repo#42` |
| Linear | `ENG-9`, `linear-ENG-9` |
| Plain label | `hotfix-login` (use as `<info-slug>`; ask for a ticket key if none was given) |

If missing, ask for the id before creating a branch.

Record:

- **`<display-id>`** — as the user gave it
- **`<ticket-slug>`** — normalized for branch segments: lowercase; strip `#`; replace spaces and `/` with `-`; keep `[a-z0-9._-]`; collapse repeated `-` (same rules as `/scratch` slugs, without the `.md` suffix). Examples: `PROJ-123` → `proj-123`, `#42` → `42`.

### 3. Resolve branch name

Branch names should be **informational** (describe the work) with the **ticket key as a prefix**, not buried under a generic `feature/` folder.

**Shape (default):**

```text
<ticket-slug>-<info-slug>
```

- **`<ticket-slug>`** — normalized work-item key (step 2); always the leading segment.
- **`<info-slug>`** — kebab-case description (~40 chars max): what the branch is for.

If only the ticket id is given and no description is available yet, use **`<ticket-slug>`** alone and prefer filling `<info-slug>` from an issue title (below) before creating when possible.

**Priority:**

1. User gave an explicit full branch name (e.g. `proj-123-add-oauth`) → use it after validating (no spaces, no `..`, no leading/trailing `/`, no `@{}` characters).
2. User gave a short description in the message → `<ticket-slug>-<info-slug>` from those words.
3. Otherwise infer from recent branches (step 1 sample), then apply defaults below.

**Infer style from existing branches** (when a clear pattern appears in the sample):

| Pattern in repo | Use |
|-----------------|-----|
| `<ticket-slug>-<info-slug>` | Same (preferred) |
| `feature/<ticket-slug>-<info-slug>` or `fix/<ticket-slug>-...` | Same path prefix **only if** the repo consistently uses it; still keep `<ticket-slug>` immediately before `<info-slug>` |
| `<ticket-slug>/<info-slug>` | Same slash form if that is the repo norm |

**Default** when no convention is clear:

```text
<ticket-slug>-<info-slug>
```

When `<info-slug>` is missing, derive it from (in order):

- Words in the user message (bug/fix/hotfix → include in slug, e.g. `fix-null-deref`)
- GitHub issue title when the id is GitHub-shaped and `gh` is available:

```bash
gh issue view <number> --json title,number
```

Sanitize title: lowercase, non-alphanumerics → `-`, trim, truncate; strip a leading duplicate of `<ticket-slug>` if the title repeats the key.

If no `<info-slug>` can be derived, use `<ticket-slug>` only.

**Proposed name:** Show `<branch>` before creating when:

- The inferred style is ambiguous, or
- A branch with that name already exists, or
- `<info-slug>` came from an issue title the user did not mention, or
- The branch would be key-only (`<ticket-slug>`) and a better description might exist

Otherwise create with the derived name.

### 4. Resolve `<base>` (integration branch)

Same order as `/git-sync` and `/cr`:

1. `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null` → strip `refs/remotes/origin/`
2. Else `main` or `master` if `origin/main` or `origin/master` exists
3. Else ask the user

### 5. Fetch and verify base

```bash
git fetch origin <base>
```

Confirm `origin/<base>` exists after fetch. If not, stop and report.

### 6. Check for collisions

```bash
git show-ref --verify --quiet refs/heads/<branch>
git show-ref --verify --quiet refs/remotes/origin/<branch>
```

| Result | Action |
|--------|--------|
| Local branch exists | Stop; report. Offer `git switch <branch>` only if user confirms. |
| Remote branch exists, not local | Stop; report. Offer `git switch -c <branch> --track origin/<branch>` only if user wants to track existing remote work. |
| No collision | Continue |

### 7. Create and check out

From the repo/worktree root, with a clean tree:

```bash
git switch -c <branch> origin/<base>
```

If `git switch` is unavailable (very old git), use:

```bash
git checkout -b <branch> origin/<base>
```

### 8. Verify

```bash
git status -sb
git branch --show-current
git log --oneline -1
git merge-base <base> HEAD
```

Confirm HEAD is on `<branch>` and matches `origin/<base>` at creation time (no extra local commits yet).

## Failure handling

| Situation | Action |
|-----------|--------|
| Dirty tree | Stop; do not create branch until clean or user stashes with explicit request. |
| `origin/<base>` missing | Stop after fetch; suggest checking remote/default branch name. |
| Invalid branch name | Explain rule violation; propose a corrected name. |
| Detached HEAD | Allowed: new branch is created from `origin/<base>`; report previous detached state. |
| Already on a feature branch | Still create from `origin/<base>` unless user asked to branch from current HEAD; if they want current HEAD as start, confirm explicitly (non-default). |

## What to return

- Ticket id and **branch name** created
- **Base** ref used (`origin/<base>`)
- Current branch and clean/dirty status
- Reminder: `/scratch <id>` for a work log, `/git-push` when ready to publish the branch

## Harness (Cursor)

Portable steps use `git` and optional `gh`. If `git fetch` fails with sandbox or permission errors, retry **Shell** with `required_permissions` including `network`. See [adapters/cursor.md](../../../adapters/cursor.md).

## Examples

| User | Branch (default style) |
|------|-------------------------|
| `/git-branch-create PROJ-123` | `proj-123` (or `proj-123-<from-issue-title>` when title is fetched) |
| `/git-branch-create #42 add oauth callback` | `42-add-oauth-callback` |
| `/git-branch-create PROJ-456 fix null deref` (bug) | `proj-456-fix-null-deref` |
