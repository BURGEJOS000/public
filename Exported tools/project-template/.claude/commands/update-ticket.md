---
description: Append a log entry to a ticket scratchpad and optionally update Next step and Status — always via ticket-log.ps1, never by direct file editing.
---

# Update ticket

Updates the ticket scratchpad via scripts. Never edit the scratchpad markdown directly.

## Input

From the user's message or current context:
- **Issue number** — required
- **Worktree path** — required
- **Log entry** — what happened (one line)
- **Next step** *(optional)* — new value for the "Next step (resume pointer)" section
- **Status** *(optional)* — `in-progress`, `in-review`, `blocked`, or `done`

If any required input is missing, ask before running.

## Procedure

```powershell
scripts/ticket-log.ps1 `
  -Issue <n> `
  -Worktree <path> `
  -Entry "<log message>" `
  [-NextStep "<next action>"] `
  [-Status "<status>"]

scripts/commit-scratchpad.ps1 -Issue <n> -Worktree <path>
```

Report the outcome to the user in one line.
