# Git Commit — Workflow

## Commit discipline

- Use the **smallest reliable model**—commit is procedural housekeeping, not design work.
- Stage **only** paths for this change; never `git add -A` unless the user explicitly asked.
- Summarize **why** in the message, not a file list; match recent repo commit style.
- Prefer this skill over re-prompting commit steps in chat.

### 1. Establish context (run in parallel)

From the workspace or active worktree root:

```bash
git rev-parse --show-toplevel
git branch --show-current
git status
git diff
git diff --cached
git log -5 --oneline
```

Optional worktree check:

```bash
git worktree list
```

| Check | Action |
|-------|--------|
| Detached HEAD | Stop; ask which branch to use. |
| Nothing to commit | Report clean tree; stop. |
| Only unstaged changes | Stage only paths the user named or that belong to the requested change; do not `git add -A` unless they asked. |

### 2. Stage

Stage **only** the files or hunks for this commit:

```bash
git add -- path/to/file
```

If the user already staged what they want, confirm with `git diff --cached` and do not add unrelated files.

### 3. Draft the message

- Summarize **why**, not a file list (1–2 sentences subject + optional body).
- Match recent commit style from `git log`.
- Accurately label the change (feature, fix, refactor, docs, test, etc.).

Show the proposed message to the user when the change is large or ambiguous; otherwise commit with the drafted message.

### 4. Commit

**Bash (preferred on Unix / Git Bash):**

```bash
git commit -m "$(cat <<'EOF'
Subject line: imperative, concise.

Optional body with context and rationale.

EOF
)"
```

**PowerShell:**

```powershell
git commit -m @"
Subject line: imperative, concise.

Optional body with context and rationale.

"@
```

### 5. Verify

```bash
git status -sb
git log -1 --stat
```

If a hook modified files after commit, report it; amend only per the amend rules above.

Create a **single new commit** on the branch checked out in the current working directory (repo root or worktree).

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Stage named paths or use already-staged changes | Push, open PR, rebase, merge |
| One commit per invocation (unless user asked for several) | `git add -A` / `git add .` unless they explicitly want everything |
| Draft message from diff + recent log style | Amending, squashing, rebasing |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** skip hooks (`--no-verify`, `--no-gpg-sign`, etc.) unless the user **explicitly** requests it.
- **Never** run destructive commands (`reset --hard`, `clean -fdx`, force-push).
- **Do not** commit files that likely contain secrets (`.env`, `credentials.json`, private keys, tokens). Warn and exclude unless the user insists after warning.
- **Do not commit** unless the user invoked this skill or **explicitly** asked to commit in the same message.
- **`git commit --amend`** only when **all** of:
  1. User explicitly requested amend, **or** the previous commit succeeded but a hook auto-modified files that must be included, **and**
  2. `HEAD` was created in this conversation by you (verify: `git log -1 --format='%an %ae'`), **and**
  3. The commit has **not** been pushed (`git status` must not show the branch behind remote only due to amend; if already pushed, do not amend unless user explicitly accepts force-push elsewhere).
- If a commit **failed** or was **rejected by a hook**, fix the issue and create a **new** commit — do not amend.

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| Hook failed | Show hook output; fix; **new** commit (no amend unless amend rules apply). |
| Empty commit | Do not use `--allow-empty` unless the user asked. |
| Wrong files staged | Reset staging for mistaken paths (`git restore --staged -- <path>`), re-stage correctly. |

## What to return

- Branch name
- Commit hash and subject (`git log -1 --oneline`)
- Files included (brief)
- Any warnings (secrets check, hook follow-up, dirty files left unstaged)

## Harness (Cursor)

Portable steps use `git` only. If commit hooks invoke network tools and fail in sandbox, retry **Shell** with permissions per [adapters/cursor.md](../../../adapters/cursor.md).
