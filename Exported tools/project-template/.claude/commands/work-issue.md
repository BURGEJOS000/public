---
description: Full end-to-end issue workflow — claim, spec, implement, PR, merge, cleanup. Reports token usage at the end.
---

# Work issue

Runs the complete issue workflow in a single session without any human checkpoints.

## Input

Issue number — from the user's message (e.g. `/work-issue 809` or `#809`). If omitted, ask.

## Procedure

### 1. Start ticket

```powershell
scripts/new-worktree.ps1 -Issue <n>
```

Capture `branch`, `worktree`, and `issueJson` from output. If worktree already exists, skip to step 2 and read the scratchpad's **Next step**. `issueJson` is a temp file with all issue fields (including body) — pass it downstream to avoid redundant gh fetches.

```powershell
scripts/claim.ps1 -Issue <n>
scripts/init-scratchpad.ps1 -Issue <n> -Worktree <worktree> -Branch <branch> -IssueJson <issueJson>
scripts/ticket-log.ps1 -Issue <n> -Worktree <worktree> -Entry "claimed issue, created worktree" -NextStep "spec" -Status "in-progress"
scripts/commit-scratchpad.ps1 -Issue <n> -Worktree <worktree> -Message "initialize scratchpad for #<n>"
```

### 2. Spec

Follow the `/spec-interview` procedure — the issue body is already in the scratchpad under `## Raw issue body`, so no `gh issue view` fetch is needed. Derive Goal, AC, Key decisions, Verification plan, and Out of scope. Write to scratchpad and commit. Do not ask clarifying questions unless the issue body is genuinely ambiguous.

### 3. Implement

Read the scratchpad **Plan / checklist**. Implement each step in the worktree. After each logical unit of work, update the scratchpad log but **do not commit it yet**:

```powershell
scripts/ticket-log.ps1 -Issue <n> -Worktree <worktree> -Entry "<what was done>" -NextStep "<what's next>"
```

Commit code changes with `git -C <worktree> commit -m "<message>"`.

Once all implementation steps are done, commit the scratchpad once:

```powershell
scripts/commit-scratchpad.ps1 -Issue <n> -Worktree <worktree>
```

### 4. Finish ticket

Follow the `/finish-ticket` procedure:

```powershell
scripts/open-pr.ps1 -Issue <n> -Worktree <worktree> -Title "<title>" -Milestone "<M?>"
```

Stop if `open-pr.ps1` exits non-zero. Capture PR number from `PR opened: <url>`.

```powershell
scripts/ticket-log.ps1 -Issue <n> -Worktree <worktree> -Entry "opened PR #<pr>" -NextStep "wait for CI" -Status "in-review"
scripts/commit-scratchpad.ps1 -Issue <n> -Worktree <worktree>
git -C <worktree> push
scripts/wait-and-merge.ps1 -PR <pr>
```

**Exit codes from `wait-and-merge.ps1`:**
- **Exit 0** (merged): continue to close-out below.
- **Exit 1** (failure or conflict): report to the user and escalate per Rule F.
- **Exit 2** (timeout — CI still pending): re-run `scripts/wait-and-merge.ps1 -PR <pr>` once. If it exits 2 again, escalate per Rule F with reason "CI still pending after two polling windows".

On exit 0 (merged):

```powershell
scripts/ticket-log.ps1 -Issue <n> -Worktree <worktree> -Entry "PR #<pr> merged" -NextStep "done" -Status "done"
scripts/release.ps1 -Issue <n> -Outcome "PR #<pr> merged"
scripts/remove-worktree.ps1 -Worktree <worktree> -Branch <branch>
```

### 5. Report

```
Issue #<n> — <title>
  PR:     #<pr> — merged
  Branch: <branch>
```
