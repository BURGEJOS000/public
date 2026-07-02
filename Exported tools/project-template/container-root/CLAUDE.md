# {{PROJECT_NAME}} — workspace root

This directory is the container for the repo's worktrees (`main`, feature branches, etc.). The canonical project instructions live in each worktree's `CLAUDE.md` / `AGENTS.md` (e.g. `main/CLAUDE.md`).

## Claude Code

- **Always work in a worktree.** Never edit or commit in the `main` checkout — for any change (incl. one-liners) create a dedicated worktree + branch under this container and open a PR.
- **Escalate PRs you leave for a human.** Whenever you decline to merge a PR because a human must act (CODEOWNERS, red CI, or requested changes), post a hidden-marker escalation comment per agents.md Rule F: `gh pr comment <N> --body "<!-- escalated:<headSha> --> 🛑 escalated to a human — <reason>."`. Do **not** escalate for transient blockers (CI still running). Canonical rules: `main/agents.md` Rule F + merge gate + `main/CLAUDE.md`.
