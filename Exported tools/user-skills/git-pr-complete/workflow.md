# Git PR Complete — Workflow

## Merge discipline

- Merge only after review passes and required checks are green.
- Use the **smallest reliable model** for merge and cleanup.
- Security-sensitive releases require an explicit review pass first—do not skip.
- Close linked tracker items when merge completes.

### 1. Resolve which PR to complete

From the workspace (or active worktree) root:

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git remote -v
```

Determine the target PR:

| User input | Action |
|------------|--------|
| PR URL | Parse number and repo from URL |
| PR number (e.g. `42`) | Use with current repo's remote |
| Branch name | Find open PR for that head branch |
| No input | Use current branch; find its open PR |
| "This PR" / current context | Same as current branch |

If multiple open PRs match, list them and ask which one.

If no open PR exists for the branch, stop and report.

### 2. Detect hosting and fetch PR readiness

```bash
git remote get-url <remote>
```

Identify the hosting service from the remote URL. Discover an installed, authenticated CLI for that host.

**GitHub (`gh`) — fetch in parallel where possible:**

```bash
gh auth status
gh pr view <number-or-branch> --json number,title,url,state,isDraft,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,baseRefName,headRefName,body,closingIssuesReferences
gh pr checks <number-or-branch>
```

For current branch with no number:

```bash
gh pr view --json number,title,url,state,isDraft,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,baseRefName,headRefName,body,closingIssuesReferences
gh pr checks
```

Record for the summary:

- PR number, title, URL
- State (`OPEN`, `CLOSED`, `MERGED`)
- Draft flag
- `mergeable`, `mergeStateStatus`, `reviewDecision`
- Check conclusions from `statusCheckRollup` and `gh pr checks`
- Base and head branches
- Candidate issues to close after merge (see step 7): `closingIssuesReferences` plus any issue numbers parsed from the PR body with closing keywords (`fixes`, `closes`, `resolves`, and `fix` / `close` / `resolve`, with optional `owner/repo#` prefix)

**Web fallback** (no CLI or auth failure): stop with install/auth steps; do not merge without verified host status.

**Other hosts:** Use the equivalent CLI (for example GitLab `glab mr view`, `glab ci status`, `glab mr merge`). Document commands used in the chat summary.

### 3. Readiness gates (all must pass)

Stop **without merging** if any gate fails. Report each blocker with a concrete fix (re-run CI, resolve conflicts, request approval, mark ready for review).

| Gate | Pass when | If fail |
|------|-----------|---------|
| **Open** | `state` is `OPEN` | If merged/closed, report final URL; stop |
| **Not draft** | `isDraft` is false | Suggest `gh pr ready` (GitHub) or host equivalent; stop unless user asked to ready + merge |
| **Mergeable** | `mergeable` is `MERGEABLE` (GitHub) or host equivalent “can merge” | If `CONFLICTING`, report conflicts; suggest rebase/sync. If `BLOCKED`, see reviews/checks |
| **Checks** | Every **required** check is `SUCCESS`, `NEUTRAL`, or `SKIPPED` (per host rules); no `FAILURE`, `ERROR`, `CANCELLED`, or `TIMED_OUT` on required checks | List failing/pending checks with names and URLs from `gh pr checks` |
| **Reviews** | `reviewDecision` is `APPROVED` when the repo requires approval; no outstanding **required** changes requested | List reviewers/status; suggest `/git-pr-cr` or human approval |
| **Merge queue / rules** | `mergeStateStatus` is not `BLOCKED` or `BEHIND` unless the user asked to update the branch and retry | Explain `BEHIND` (branch out of date with base) or policy blocks |

**Pending checks:** If required checks are still `IN_PROGRESS` or `PENDING`, stop and report — do not poll indefinitely unless the user asked to wait and retry.

**Optional checks:** Failing **optional** checks alone do not block merge unless repo policy treats them as required; note them in the summary.

### 4. Confirm merge method (when ambiguous)

| Situation | Action |
|-----------|--------|
| User named method (`squash`, `rebase`, `merge`) | Use that method |
| Repo has one allowed method | Use it |
| Multiple methods allowed and unclear | Ask once: merge commit, squash, or rebase |

**GitHub examples:**

```bash
gh pr merge <number-or-branch> --merge
gh pr merge <number-or-branch> --squash
gh pr merge <number-or-branch> --rebase
```

Omit method flags only when the host selects the repository default automatically.

**Delete head branch:** Add the host’s delete-branch flag only if the user asked (for example `gh pr merge --delete-branch` on GitHub).

**Auto-merge:** Use `--auto` only if the user asked to **enable auto-merge** when checks pass, not for immediate merge when already green.

### 5. Merge

Verify host CLI auth immediately before merging.

**GitHub:**

```bash
gh pr merge <number-or-branch> --<merge|squash|rebase> [other flags per step 4]
```

Use `--repo owner/repo` when the PR is not in the current repository.

**Other hosts:** Use the documented merge command (for example `glab mr merge <iid>` with appropriate flags).

If merge fails (permissions, policy, race with new commits), capture the error, re-run step 2 briefly, and report — do not retry in a loop without user direction.

### 6. Verify

```bash
gh pr view <number-or-branch> --json state,mergedAt,mergeCommit,url
```

Confirm `state` is `MERGED` (or host equivalent). Return the PR URL and merge commit SHA when available.

Run step 7 only when the outcome is **Merged** or **Already merged** (verified `MERGED` state). Do **not** close issues when merge was blocked or skipped.

### 7. Close linked issues (GitHub)

After the PR is merged, close every **linked** issue that is still open. Do not close issues that were not tied to this PR.

**Resolve issue numbers** (dedupe):

1. `closingIssuesReferences` from step 2 (preferred).
2. Issue numbers from the PR **body** that use GitHub closing keywords (`fixes #N`, `closes owner/repo#N`, etc.).
3. If the user named a single issue number or URL in the same message, include it only when it clearly matches this PR (same repo and referenced in the PR or branch context).

If no candidates are found, report **No linked issues to close** and stop this step.

**Per issue** (use `--repo owner/repo` when not in the current repository):

```bash
gh issue view <number> --json number,title,state,url
```

| `state` | Action |
|---------|--------|
| `CLOSED` | Note already closed (often auto-closed by GitHub when the PR body had a closing keyword); do not run `gh issue close` again |
| `OPEN` | Close with a comment that references the merged PR |

**Close comment** (adjust host wording; keep the PR link):

```text
Resolved in #<pr-number> — <pr-url>
```

Example:

```bash
gh issue close <number> --comment "Resolved in #42 — https://github.com/owner/repo/pull/42"
```

Use `--reason completed` when the fix shipped in the merge. Do not use `not planned` for post-merge closure.

If `gh issue close` fails because the issue was closed between view and close (race or auto-close), re-check state and report as already closed.

**Other hosts:** After a successful MR merge, close linked issues with the host CLI and a comment that references the MR (for example GitLab `glab issue close` with MR URL). Skip when the host already closed them on merge.

**Merge** an open **pull request** (or **merge request**) on the hosting service after verifying it is mergeable and ready to land. Do not merge unless this skill was invoked or the user **explicitly** asked to merge in the same message.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Resolve target PR, verify checks/reviews/mergeability | Force-merge, bypass branch protection, or admin-override |
| Report blockers when not ready | Rewriting history, squash/rebase locally, or force-push |
| Merge with the host’s default or explicit merge method | Closing the PR without merging |
| After a successful merge: close linked issues with a comment that references the PR | Closing unrelated issues or issues the user did not link to the PR |
| Optional: delete head branch after merge (host flag) | Editing PR title/body, adding labels, or posting review comments (except issue close comments) |
| Return merge commit / result URL and issue-close outcomes | Committing or pushing from the local workspace |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** force-merge, use `--admin`, or bypass required checks/reviews unless the user **explicitly** asked in the same message — and warn that branch protection may still block the merge.
- **Never** merge a **draft** PR unless the user explicitly asked to mark it ready and merge in the same message.
- **Never** merge when `mergeable` is `CONFLICTING` or required checks are failing — stop and report what is blocking.
- Use the **host-appropriate CLI or web UI** — do not assume a single provider.
- **Do not** merge unless the user invoked this skill or **explicitly** asked to merge in the same message.

## Workflow

## Failure handling

| Situation | Action |
|-----------|--------|
| No open PR for branch | Report; suggest `/git-pr` if work is not yet proposed |
| Checks failing or pending | List checks; stop |
| Conflicts | Stop; suggest sync with base branch |
| Approvals missing | Stop; list review status |
| Draft PR | Stop unless user asked ready + merge |
| Auth / CLI missing | Install/auth steps; no merge |
| Merge succeeded but branch delete failed | Report merged URL; note branch cleanup may be manual |
| Merge succeeded; issue close failed | Report merged PR; list issue numbers and errors; user may close manually |
| No linked issues | Report; merge outcome unchanged |
| User requested bypass | Warn about policy; attempt only with explicit admin/bypass flags they named |

## What to return

- **Outcome:** Merged | Blocked (not merged) | Already merged
- **PR:** number, title, URL
- **Base ← head:** branch names
- **Readiness:** checks summary, review decision, mergeable state
- **Merge:** method used, merge commit SHA (if available)
- **Issues:** numbers closed, already closed, or none found; close-comment text or errors
- **Blockers:** concrete list when not merged

Do not force-push, commit locally, or open a new PR unless the user asks in the same message.

## Harness (Cursor)

Portable steps use `git` and the host CLI (`gh`, etc.). Steps 2–7 **require** network. If commands fail with sandbox errors, retry **Shell** with `required_permissions` including `network` (and `git_write` only if unrelated sandbox blocks apply). See [adapters/cursor.md](../../../adapters/cursor.md).
