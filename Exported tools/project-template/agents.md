# Agent Notes

- **Be concise.** Return only necessary information — no padding, no trailing summaries, no restating what was just done.
- Tech stack: {{TECH_STACK_ONE_LINER}}
- **Deploys are tag-gated** (adapt to your CI): merging to `main` validates but doesn't deploy — push `qa-*` for QA, `prod-*` for prod (independent, no auto-cascade). See `.github/workflows/ci.yml`.
- All changes go through a PR vs `main`. Never push commits directly to `main`.

## Work-tracking protocol (MANDATORY)

**Identity** — every comment must name you: `claude-interactive (<git-user>)`.

**Rule A — Every PR links to an issue AND a milestone.** PR body must contain `Closes/Fixes/Resolves #<n>` and the PR must carry a milestone matching the issue's. Create an issue first if none exists. Hard-enforced by `.claude/hooks/require-pr-linkage.sh`.

> Branch naming: `m<N>/<type>/<rest>` where `m<N>` is the lowercase milestone (`M2` → `m2`). The `.github/workflows/branch-naming.yml` CI check fails any new PR whose prefix doesn't match its issue's milestone. Branches not starting with `m<N>/` are grandfathered.

**Rule B — Claiming an issue.** Before starting, run the `gh` commands in `docs/agent-ref.md#rule-b`.

**Rule C — Working a PR.** When you begin reviewing or fixing, run the `gh` commands in `docs/agent-ref.md#rule-c`.

**Rule D — Done working.** Remove label and post closing comment — see `docs/agent-ref.md#rule-d`.

**Rule E — Before opening a PR: test gate.**
**Test gate:** {{TEST_GATE_COMMANDS — e.g. `pnpm exec turbo run lint typecheck build test --affected`}}. Must be green. Fallback: full lint/typecheck/test/build if an affected-scoped run can't resolve a base. See `scripts/run-gate.ps1`.

**Rule F — Escalation.** When a human must act (red PR you can't fix, unresolvable review), post a hidden-marker comment — see `docs/agent-ref.md#rule-f` for the exact format.

**Rule G — Ticket scratchpad.** Keep `docs/tickets/issue-<n>.md` (copy `docs/tickets/_template.md` on first claim). The scratchpad follows the **spec → verifier** pattern: **Goal / decision** + **Summary** (spec), **Acceptance criteria** + **Verification plan** (verifier), **Key decisions to verify** (human must OK before proceeding).

- **On claim:** fill header; copy Goal/decision and AC from the issue. Non-trivial → run **`/spec-interview`** first. File exists and scratchpad not already in context → read it, follow **Next step**, don't re-derive. If this session created or already read the scratchpad, use the in-context version — do not re-read. Key decisions are informational — proceed without waiting for human sign-off.
- **While working:** append checklist, decisions, and timestamped log as you go; keep **Next step** current; execute **Verification plan** before PR; commit scratchpad alongside code (not committed = lost on worktree removal).
- **On done (Rule D):** set `Status: done`, record PR link, check off AC and verification rows, add closing log entry.
- **To resume a killed session:** see `docs/agent-ref.md#resume`.

## Merge gate (you are the only gate)

No GitHub branch protection — you are the only gate. Rules are mandatory.

1. **All checks green + PR linked.** `gh pr view <N> --json statusCheckRollup,mergeable,reviewDecision,milestone,closingIssuesReferences`. Every check `conclusion: SUCCESS`. PR needs `Closes/Fixes/Resolves #<n>` + milestone. Do not merge on `IN_PROGRESS`, `PENDING`, or `FAILURE`.
2. **No bypass.** Never `--admin`, never force-merge, never disable checks.
3. **CODEOWNERS gate.** PRs touching CODEOWNERS-protected paths ({{PROTECTED_PATHS}}) require human review before merge. Tool-level guard: `.claude/hooks/require-codeowners-approval.sh` (suspend by creating `.claude/codeowners-suspended`).
4. **Deploys are tag-gated.** Merging validates only. Push `qa-*` → QA, `prod-*` → prod (independent). `prod-*` is the production release — QA sign-off required first.
5. **Squash only.** Always `gh pr merge <N> --squash`. PR title/body become the squash commit.
6. **Escalate what you don't merge** (Rule F). Post `<!-- escalated:<headSha> --> 🛑 …` when a human must act. Don't escalate for transient blockers (CI still running).
7. **Milestone-close gate — human-only.** Never close a milestone sign-off issue or complete a milestone.

## Worktrees

- **Every ticket gets its own worktree.** Never work directly on `main`. Use `git worktree add` or `/git-worktree-create`.
- Worktree **directory** name is flat (e.g. `m4-feat-calendar-ui`); branch carries the full `m<N>/<type>/<rest>` name. Worktrees live at `{{WORKTREE_ROOT}}/<slug>`.
- After PR merges: `git worktree remove <path> --force` then `git branch -d <branch>`.

## Session & context hygiene

- **Compact manually at ~60% context.** Don't rely on auto-compaction (it fires at peak rot). At ~60%, do a summary → `/clear` → paste handoff: capture decisions, shipped work, key files, running state, verification, open questions.
- **New unrelated task → new session.** Clear and start fresh; load only artifacts relevant to the new task. Don't run marathon sessions when project memory is set up.
- **Use sub-agents for exploration and research.** Delegate open-ended searches and large reads to an Explore/Agent sub-agent with fresh context. Main session receives only the synthesized result — raw tool output never enters main history.
- **Side-channel quick lookups.** For fast one-shot questions (symbol location, file content), spawn a sub-agent or use a direct Grep/Glob rather than adding the full output to main history.
- **After a failed attempt, rewind — don't layer.** Use conversation rewind to drop polluting history instead of stacking "try again" messages. Compound error context degrades future output.
- **When the model repeats a mistake, fix `agents.md`.** A repeated mistake means the agent docs are missing a constraint. Update the rule here, not just the next prompt — so the fix persists across sessions.
- **Assign stronger model to planning, faster to execution.** Once a plan is approved, a smaller/faster model can execute bounded slices. Reserve frontier model for architecture, ambiguous decisions, and security-sensitive paths.
- **Discard the branch when output is wrong >50% of the time.** Patching bad code compounds the problem. Discard the branch, amend the plan/prompt (call out past mistakes explicitly), and regenerate from a clean state.

## Database Migrations

{{MIGRATION_POLICY — if your DB doesn't support atomic rollbacks (e.g. Cloudflare D1), keep migrations additive only: new columns get DEFAULT values, new tables/indexes use IF NOT EXISTS, never DROP COLUMN or change a column type, multi-step deprecation for any column removal.}}
