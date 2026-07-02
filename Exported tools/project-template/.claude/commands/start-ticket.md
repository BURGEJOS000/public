---
description: Claim an issue, create its worktree, and initialize its ticket scratchpad — steps 1–4 of the ticket workflow.
---

# Start ticket

Sets up everything needed to begin work on an issue. All steps run via a single script.

## Input

Issue number — from the user's message (e.g. `/start-ticket 809` or `#809`). If omitted, ask.

## Procedure

```powershell
scripts/start-ticket.ps1 -Issue <n>
```

The script runs in two phases:
- **Phase 1 (parallel):** `new-worktree.ps1` (git worktree + pnpm install) and `claim.ps1` (GitHub label + comment) run concurrently.
- **Phase 2 (sequential):** `init-scratchpad.ps1` → `ticket-log.ps1` → `commit-scratchpad.ps1`.

On resume (worktree or scratchpad already exists), the script detects this automatically and prints the **Next step** from the scratchpad instead of re-initializing.

## Output to user

Relay the script's output verbatim. On a fresh start it ends with:

```
Ticket #<n> started
Branch  : <branch>
Worktree: <worktree>
Next    : /spec-interview <n>
```

On resume, it prints the scratchpad **Next step** pointer.
