# Scripts

## Ticket workflow

| Script | Purpose |
| --- | --- |
| `new-worktree.ps1` | Fetch issue details, derive branch/slug names, `git worktree add` off `origin/main`; prints `branch=` and `worktree=` |
| `claim.ps1` | Add `in-progress` label and post claim comment on an issue or PR |
| `init-scratchpad.ps1` | Copy template to `docs/tickets/issue-<n>.md` and fill the header; no-op if file exists |
| `ticket-log.ps1` | Append a timestamped log entry; optionally update Next step and Status |
| `commit-scratchpad.ps1` | `git add` + `git commit` the scratchpad in a worktree |
| `release.ps1` | Remove `in-progress` label and post closing comment on an issue or PR |
| `open-pr.ps1` | Run gate, push branch, `gh pr create` with `Closes #n` + milestone |
| `run-gate.ps1` | Affected-scoped lint + typecheck + build + test (e2e excluded); exits 0 green |
| `merge-pr.ps1` | Check CI status; squash-merge if all green, exit 2 if pending, exit 1 if failed |
| `wait-and-merge.ps1` | Poll `merge-pr.ps1` until exit 0 (merged) or exit 1 (failure) |
| `remove-worktree.ps1` | `git worktree remove` + `git branch -d` after a PR merges |

## CI

| Script | Purpose |
| --- | --- |
| `ci/check-migrations.sh` | Additive-only migration safety guard used by CI |
| `automation/should-validate.ps1` | Detects whether changed files require the validate gate (called by CI, not by loops) |
