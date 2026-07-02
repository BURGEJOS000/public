# Exported Claude Code Toolkit — agent-driven GitHub workflow

Exported from the GroupTripPlanner project (2026-07-01). Everything Claude Code uses to run
that project's agent workflow: worktree-per-ticket development, issue claiming, ticket
scratchpads, PR gates, squash-merge discipline, escalation to humans, and supporting skills.

## Quickest setup (single prompt)

Open Claude Code in your new project and paste the contents of `SETUP-PROMPT.md`
(fill in the two blanks at the top first). Claude will copy files, replace the
`{{TOKENS}}`, and wire everything up.

## What's in here

### `project-template/` — goes into your repo
| Path | What it is |
|---|---|
| `CLAUDE.md`, `agents.md` | Project instructions: work-tracking rules A–G, merge gate, worktree policy, session hygiene. `CLAUDE.md` imports `agents.md`. Contains `{{TOKENS}}` to fill. |
| `.claude/settings.json` | Hook wiring (worktree guard, CODEOWNERS guard, PR-linkage guard, QA-deploy reminder) + preview-tool permissions. |
| `.claude/commands/` | Slash commands: `/work-issue` (full claim→spec→implement→PR→merge pipeline), `/start-ticket`, `/spec-interview`, `/update-ticket`, `/finish-ticket`, `/design-audit`. |
| `.claude/hooks/` | Bash hooks enforcing: edits only inside worktrees, CODEOWNERS-protected paths, PR must link issue+milestone, QA-deploy reminder after merges. |
| `.claude/workflows/work-all-unblocked-issues.js` | Swarm driver: works all unblocked issues in parallel sessions. |
| `scripts/*.ps1` | The deterministic backbone the commands call: `claim`, `new-worktree`, `init-scratchpad`, `ticket-log`, `commit-scratchpad`, `open-pr`, `run-gate`, `wait-and-merge`, `merge-pr`, `release`, `escalate`, `resume-ticket`, `select-issues`, `start-ticket`, `remove-worktree`, `check-branch-name`. |
| `scripts/Open 6 Claude Session.bat` | Launches a 6-session Claude swarm in Windows Terminal tabs. |
| `docs/agent-ref.md` | Command templates for rules B/C/D/F and session resume. |
| `docs/tickets/_template.md`, `README.md` | Ticket scratchpad template (spec → verifier pattern) and convention. |
| `.github/workflows/` | Workflow-automation CI: `branch-naming.yml` (branch prefix must match issue milestone), `release-claim.yml`, `sweep-stale-claims.yml` (stale `in-progress` label sweeper), `auto-ready-on-unblock.yml`. `runs-on` reset to `ubuntu-latest`; original self-hosted label noted inline. |
| `container-root/CLAUDE.md`, `AGENTS.md` | Instructions for the *worktree container* directory (the parent folder that holds `main/` + feature worktrees). Only needed if you adopt the container layout. |

### `user-skills/` — goes into `~/.claude/skills/` (user-level, machine-wide)
Generic, no tokens needed: `git-branch-create`, `git-commit`, `git-pr`, `git-pr-complete`,
`git-pr-cr`, `git-push`, `git-squash`, `git-sync`, `git-worktree-create`,
`github-issue-list`, `github-issue-review`, `milestone-status`, `refactor-skill`,
`scratch`, `ship-pr`, `web-perf`.

### `optional-stack-skills/` — only if your stack matches
`clerk/` (Clerk auth: setup, backend API, custom UI, Expo, orgs, testing, webhooks)
and `cloudflare/` (Workers/D1/etc.). Skip these if you don't use Clerk or Cloudflare.

## Tokens to replace in `project-template/`

| Token | Meaning | Example |
|---|---|---|
| `{{REPO_SLUG}}` | GitHub `owner/repo` | `alice/MyApp` |
| `{{PROJECT_NAME}}` | Human project name | `MyApp` |
| `{{WORKTREE_ROOT}}` | Container dir holding all worktrees | `C:/_git/MyApp` |
| `{{WORKTREE_ROOT_LOWER}}` | Same, lowercase + forward slashes (used by the worktree-guard hook's normalized compare) | `c:/_git/myapp` |
| `{{GIT_USER}}` | GitHub username used in agent identity comments | `alice` |
| `{{ENV_PREFIX}}` | Env-var prefix for overrides | `MYAPP` |
| `{{PKG_SCOPE}}` | pnpm/npm workspace scope (run-gate only) | `myapp` |
| `{{RUNNER_LABEL}}` | Self-hosted runner label, if you use one | `myapp-windows` |
| `{{TECH_STACK_ONE_LINER}}`, `{{TEST_GATE_COMMANDS}}`, `{{PROTECTED_PATHS}}`, `{{MIGRATION_POLICY}}` | Prose blanks in `agents.md` — describe your stack, gate, CODEOWNERS paths, migration rules | — |

## Things to adapt (not just token-fill)

- **`scripts/run-gate.ps1`** assumes pnpm + Turborepo. Replace the gate commands if your build differs.
- **`.claude/hooks/require-codeowners-approval.sh`** hardcodes the protected path patterns
  (`apps/api/src/worker.ts`, `apps/api/migrations/`, `apps/mobile/src/auth/`). Edit the
  `case` block to your own sensitive paths, or delete the hook + its `settings.json` entry.
- **`.claude/hooks/qa-deploy-reminder.sh`** assumes tag-gated deploys (`qa-*`/`prod-*`). Remove if N/A.
- **GitHub prerequisites:** milestones named `M<N> …`, an `in-progress` label, `blocked:*`
  labels (optional), and `gh` CLI authenticated.
- **Windows-centric:** the `.ps1` scripts and the `.bat` swarm launcher assume Windows
  (PowerShell 5.1+). The hooks are bash and run under Git Bash. On macOS/Linux, ask Claude
  to port `scripts/*.ps1` — they're small and self-contained.

## The workflow in one paragraph

Every GitHub issue gets: a claim comment + `in-progress` label (`claim.ps1`), a dedicated
git worktree + `m<N>/<type>/<slug>` branch (`new-worktree.ps1`), and a committed scratchpad
`docs/tickets/issue-<n>.md` (`init-scratchpad.ps1`, spec'd via `/spec-interview`). Work is
logged with `ticket-log.ps1`. Before a PR: the test gate (`run-gate.ps1`) must be green. The
PR must link the issue and carry its milestone (hook-enforced), then `wait-and-merge.ps1`
polls CI and squash-merges. `release.ps1` posts the closing comment and removes the label;
the worktree is removed. Anything a human must decide gets an escalation comment
(`escalate.ps1`). `/work-issue` runs this whole pipeline end to end; the workflows JS +
`.bat` file run it as a multi-session swarm.
