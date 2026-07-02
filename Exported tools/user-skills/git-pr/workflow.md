# Git PR — Workflow

## PR discipline

- Open PR only after implementation and local verification—not on compile-only success.
- Use a **fast / bounded model**; PR creation is procedural.
- Schedule `/cr-all` or `/git-pr-cr` before merge when risk warrants it.
- Group agent work into reviewable PRs with a clear summary and test plan.

### 1. Establish context (run in parallel)

```bash
git status -sb
git diff
git diff --cached
git branch -vv
git remote -v
git log -10 --oneline
```

Resolve `<remote>` (default: the repo’s primary remote, often `origin`) and `<base>` (integration branch):

**`<base>`** — same rules as code review:

1. `git symbolic-ref refs/remotes/<remote>/HEAD 2>/dev/null` → strip `refs/remotes/<remote>/`
2. Else `<remote>/main` or `<remote>/master` if present
3. Else local `main` or `master`
4. If unclear, ask the user

Then:

```bash
git fetch <remote> <base> 2>/dev/null || true
git log <base>..HEAD --oneline
git diff <base>...HEAD --stat
git diff <base>...HEAD
```

Use **triple-dot** (`<base>...HEAD`) for PR-scoped diff.

| Check | Action |
|-------|--------|
| Detached HEAD | Stop; ask which branch. |
| On `<base>` with no branch commits | Stop; need a feature branch or commits first. |
| Dirty tree | Note uncommitted work; PR covers **pushed commits** only unless user commits first. |
| No remote | Stop; report missing remote. |

### 2. Detect hosting from the remote URL

```bash
git remote get-url <remote>
```

From the URL hostname and path, identify which service hosts the repo. If the user named a preferred CLI or the repo documents one, use that.

Otherwise, discover an installed, authenticated CLI for that host (check `PATH` and auth status). If none is available, use the **web fallback** in step 5.

### 3. Ensure remote is up to date

If the branch has no upstream or is ahead of remote, push before opening the PR (same safety as git-push):

```bash
git rev-parse --abbrev-ref @{upstream} 2>/dev/null || echo "no-upstream"
```

**First push:**

```bash
git push -u <remote> HEAD
```

**Later pushes:**

```bash
git push
```

If push is rejected (non-fast-forward), stop and explain; do not force-push unless explicitly requested.

### 4. Draft PR title and body

- **Title:** concise, reflects the main outcome (not “WIP” unless user wants draft).
- **Summary:** 1–3 bullets of what changed and **why**.
- **Test plan:** checklist a reviewer can run.

Analyze **all** commits on the branch since `<base>`, not only the latest commit.

### 5. Create the PR / MR

Use the host CLI when available. Typical flags (names vary by CLI):

- title and body/description
- source branch (`<head>`) and target/base branch (`<base>`)
- optional draft and reviewer assignees

**Bash body example** (adapt command and flags to the host CLI):

```bash
<host-cli> <create-pr-subcommand> \
  --title "Title here" \
  --body "$(cat <<'EOF'

## Summary
- ...

## Test plan
- [ ] ...

EOF
)"
```

**PowerShell** (body): use a here-string or a temp file with the host CLI’s body-file flag when supported.

**Web fallback** (no CLI or auth failure): construct the host’s “new PR/MR” or compare URL from the remote URL and branch names; open or return that URL and provide the drafted title/body for the user to paste. Do not fail silently — always return a usable next step.

### 6. Verify

Use the host CLI’s view/show command when available. Otherwise confirm the PR URL from the create output or the web UI.

Return the PR/MR URL.

**After create:** Do not merge or run **wf-close** in the same turn unless the user explicitly asked. Report that the workflow waits for host **approval** and required checks; suggest `/wf-status <id>` and resume with `/wf-run <id> from close` (or `/wf-close <id>`) when `reviewDecision` is `APPROVED` and checks pass.

Create a **pull request** (or **merge request**) for the branch checked out in the current working directory on whatever service hosts the remote.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Preflight, push if needed, open PR/MR on the detected host | Force-push, rewrite history, merge the PR |
| PR body from commits + `git diff <base>...HEAD` | Committing unstaged work (offer `/git-commit` first) |
| Set upstream on first push | Changing base branch after create (note if user must do it in the UI) |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** force-push unless the user **explicitly** asked; warn before force-push to `main` or `master`.
- **Never** skip hooks on commit (this skill does not commit by default).
- Use the **host-appropriate CLI or web UI** for PR/MR operations — do not assume a single provider or CLI.
- **Do not** open a PR unless the user invoked this skill or **explicitly** asked in the same message.

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| PR already exists for branch | Report existing PR URL; do not create a duplicate unless user asks. |
| No commits vs `<base>` | Stop; nothing to propose. |
| Push/auth failed | Fix credentials/access; do not open PR on unpushed work without user consent. |
| Host unknown or CLI missing | Use web fallback URL or ask which host/CLI to use. |

## What to return

- PR/MR URL
- Detected host (if known)
- Base branch and head branch
- Whether a new push was required
- Short summary of what the PR contains
- **Next:** wait for review approval and checks; then `/wf-run <id> from close` or `/wf-close <id>` when ready (not in the same invocation as create unless the user explicitly continues after approval)

Do not merge the PR unless the user explicitly asks in the same message.

## Harness (Cursor)

Portable steps use `git` and the host CLI (`gh`, etc.). If fetch/push/create fails with sandbox or permission errors, retry **Shell** with `required_permissions` including `network` and `git_write` when needed. See [adapters/cursor.md](../../../adapters/cursor.md).
