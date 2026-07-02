# git-worktree-create — Workflow

Add a **new linked worktree** (or attach to an existing branch) for a **ticket / issue identifier**, with a dedicated feature branch based on the latest remote integration branch.
## Worktree discipline

- **Git worktrees** give each agent an isolated directory and branch—use for side tasks and parallel lanes.
- Side task while mid-PR → new worktree + separate session; do not mix unrelated work on one branch.
- Add a worktree setup hook (deps, env) so branches are runnable before `/wf-implement`.
- To compare models on the same plan, run parallel worktrees with the same spec and pick the best diff.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Normalize ticket id → branch slug; create branch + worktree | Push, commit, open PR, sync, or delete worktrees |
| `git fetch` + `git worktree add` from `origin/<base>` | `git worktree remove`, `prune`, or `reset --hard` |
| Reuse existing branch if it is not checked out elsewhere | Checking out a branch already active in another worktree |
| Default sibling worktree path; honor user path or repo convention | — |
| Optional bootstrap via `/scratch` for the same id | Modifying `.gitignore` for worktree directories |
| Invoked as phase 4 of `/wf-run` when orchestrating a full ticket workflow | — |
| Move agent workspace to the new worktree via MCP when available (see §7) | — |

## Safety (non-negotiable)

- **Never** update git config.
- **Never** skip hooks.
- **Never** run destructive git (`reset --hard`, `clean -fdx`, `worktree remove`, `branch -D`) unless the user **explicitly** asked in the same message.
- **Never** overwrite a non-empty directory at the worktree path.
- **Do not** create a worktree unless the user invoked this skill or **explicitly** asked to create a worktree for a ticket in the same message.
- If the target branch is **already checked out** in another worktree, **stop** and report that worktree path — do not force.

## Workflow

Read and follow [git-worktree-create/SKILL.md](scripts/child.md#workflow) for the full 7-step workflow: ticket identifier and branch name, establishing context, resolving the integration branch and worktree path, creating the branch and worktree, switching workspace via Cursor MCP, and optional follow-ups.

## Failure handling

| Situation | Action |
|-----------|--------|
| `git worktree add` fails (path, permissions, locked files) | Show stderr; do not delete partial directories unless the user asks to clean up. |
| `origin/<base>` missing | Show `git branch -r`; ask user to fetch or name the correct base. |
| Branch name invalid or collides with protected naming | Suggest an alternate `feature/<slug>` variant; ask before creating. |
| Submodule / sparse-checkout repo | Report if add fails; suggest manual steps — do not disable hooks or change config. |

## What to return

After success, briefly state:

- Ticket id (as given) and branch name `<branch>`
- Absolute worktree path `<wt-path>`
- Integration branch used (`origin/<base>` at fetch time)
- Whether the branch was **new** or **existing**
- Whether the agent workspace was moved via MCP (§6) or the user should open `<wt-path>` manually
- Reminder: primary checkout is unchanged; push/commit happen from the worktree when the user works there

Do not push, commit, or open a PR from this skill unless the user explicitly asks in the same message.
