# {{PROJECT_NAME}} — workspace root

This directory is the container for the repo's worktrees (`main`, feature branches, etc.). The canonical project instructions live in each worktree's `AGENTS.md` / `AGENTS.md` (e.g. `main/AGENTS.md`).

## Codex

- **Always work in a worktree.** Never edit or commit in the `main` checkout — for any change (incl. one-liners) create a dedicated worktree + branch under this container and open a PR.
- **Escalate PRs you leave for a human (the `needs-human` label is retired — never recreate it).** Whenever you decline to merge a PR because a human must act (out of lane, CODEOWNERS, red CI = merge conflict or any check `FAILURE`/`ERROR`, or requested changes), post a hidden-marker escalation comment per agents.md **Rule F**: `gh pr comment <N> --body "<!-- escalated:<headSha> --> 🛑 **<agent>** escalated to a human — <reason>."`. Do **not** escalate for transient blockers (CI still `IN_PROGRESS`/`PENDING`/`QUEUED`, or a deferred merge); for `blocked:*`-held work just leave the existing `blocked:*` label. Canonical rules: `main/agents.md` Rule F + merge gate (rule 7) + `main/AGENTS.md`.
