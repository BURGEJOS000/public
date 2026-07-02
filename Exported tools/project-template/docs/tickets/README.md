# Ticket scratchpads (`docs/tickets/`)

One file per issue: `docs/tickets/issue-<n>.md`. Copy `_template.md` to start. See **agents.md Rule G** for the full protocol.

**Commit the scratchpad alongside your code — a scratchpad not committed is lost when a worktree is removed.**

## Resuming a killed session

1. If the worktree still exists, read `docs/tickets/issue-<n>.md` there.
2. If the worktree is gone but the branch was pushed: `git worktree add -B <branch> <slug-path> origin/<branch>`, then read the committed scratchpad.
3. Follow **Next step (resume pointer)** → continue from the first unchecked step. Do not restart from scratch.
