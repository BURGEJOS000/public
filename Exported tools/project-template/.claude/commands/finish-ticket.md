---
description: Gate, open PR, wait for CI, and squash-merge — the final steps of the ticket workflow.
---

# Finish ticket

Closes out a completed issue. All steps run via scripts.

## Input

From the user's message or scratchpad header:
- **Issue number** — required
- **Worktree path** — required
- **Branch** — required (e.g. `m4/feat/issue-809`)
- **PR title** — required (`feat:` / `fix:` / `chore:` + description)
- **Milestone** — required (e.g. `M4`); read from scratchpad header if not given
- **PR body** *(optional)* — extra context; `Closes #<n>` is always appended by the script

Read `docs/tickets/issue-<n>.md` in the worktree to fill missing inputs.

## Procedure

### 1. Gate + open PR

```powershell
scripts/open-pr.ps1 `
  -Issue <n> `
  -Worktree <path> `
  -Title "<title>" `
  -Milestone "<M?>" `
  [-Body "<extra body>"]
```

`open-pr.ps1` runs the gate internally. Stop if it exits non-zero — do not open the PR on a red gate.

Capture the PR number from the output line `PR opened: <url>`.

### 2. Log the PR opening

```powershell
scripts/ticket-log.ps1 `
  -Issue <n> `
  -Worktree <path> `
  -Entry "opened PR #<pr>" `
  -NextStep "wait for CI, then merge" `
  -Status "in-review"

scripts/commit-scratchpad.ps1 -Issue <n> -Worktree <path>
git -C <path> push
```

### 3. Wait for CI and merge

```powershell
scripts/wait-and-merge.ps1 -PR <pr>
```

- **Exit 0** — merged. Continue to step 4.
- **Exit 1** — a check failed or conflict. Report to the user. If fixable, push a fix and re-run from step 1. Otherwise escalate.

### 4. Close out

Update the scratchpad first (it lives in the worktree, so it must be written before the worktree is removed), then release the GitHub label and remove the worktree **in parallel**:

```powershell
# 4a. Update scratchpad (must complete before worktree removal)
scripts/ticket-log.ps1 `
  -Issue <n> `
  -Worktree <path> `
  -Entry "PR #<pr> merged" `
  -NextStep "done" `
  -Status "done"

# 4b. Release label (GitHub API) + remove worktree (local git) — independent, run in parallel
$scriptDir = "{{WORKTREE_ROOT}}/main/scripts"
$jRelease  = Start-Job { & "$($using:scriptDir)\release.ps1"        -Issue $using:n    -Outcome "PR #$($using:pr) merged" }
$jRemove   = Start-Job { & "$($using:scriptDir)\remove-worktree.ps1" -Worktree $using:path -Branch $using:branch }
$null = Wait-Job $jRelease, $jRemove
Receive-Job $jRelease, $jRemove
Remove-Job  $jRelease, $jRemove -Force
```

## Rules

- Never open the PR if `open-pr.ps1` exits non-zero.
- Never merge except via `wait-and-merge.ps1` → `merge-pr.ps1 --squash`.
- Never skip the release step — the `in-progress` label must be removed on completion.
