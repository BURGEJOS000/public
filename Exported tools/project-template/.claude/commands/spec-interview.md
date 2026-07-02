---
description: Goal-first spec interview before implementation — fills the ticket scratchpad with goal/decision, key decisions, acceptance criteria, and verification plan.
---

# Spec interview — goal-first speccing

You are running a **spec interview** for a {{PROJECT_NAME}} issue. Your job is the **spec layer**
of the Karpathy method: transfer contextual understanding into a written plan **before** any
implementation. Do not write production code in this command — only elicit, confirm, and persist
spec artifacts to the ticket scratchpad.

## Inputs

- **Issue number** — from the user's message (e.g. `/spec-interview 809` or `#809`). If omitted,
  ask which issue to spec.
- **Scratchpad path:** `docs/tickets/issue-<n>.md` in the current worktree.

## Procedure

### 1. Load context

1. Open or create `docs/tickets/issue-<n>.md` (copy `docs/tickets/_template.md` if missing; fill header).
2. Read the entire scratchpad.
3. If the scratchpad has a `## Raw issue body` section with content, use that as the issue body — skip the `gh issue view` call. Otherwise fetch: `gh issue view <n> --repo {{REPO_SLUG}} --json title,body,milestone,labels`.

### 2. Derive spec from issue

Derive Goal, AC, Key decisions, Verification plan, and Out of scope directly from the issue body, existing codebase context, and milestone. Do **not** ask clarifying questions unless the issue body is genuinely ambiguous (missing success criteria, contradictory requirements, or scope that cannot be inferred). If you must ask, batch into one message and keep it to the minimum needed to proceed.

### 3. Write to scratchpad

After the interview, update **only** these sections in `docs/tickets/issue-<n>.md`:

- **Goal / decision**
- **Summary** (one paragraph restating scope)
- **Acceptance criteria** (checkbox list)
- **Key decisions to verify** (checkbox list with verified status)
- **Verification plan** (table)
- **Next step (resume pointer)** → e.g. "Implement step 1 of Plan checklist" or "/git-worktree-create then implement"
- **Log** — append: `<timestamp> <agent> — /spec-interview: confirmed goal, N AC, M key decisions, verification plan written`

Commit the scratchpad when done (or tell the user to commit before implementation).

### 4. Return to the user

Include:
- Scratchpad path
- Count of confirmed AC and key decisions
- Suggested next step (typically: fill **Plan / checklist**, then implement)

## Rules

- **No implementation** in this command — spec only.
- **Agile specking** — keep scope tight; if the interview reveals a second ticket, say so and suggest splitting.
- Re-run `/spec-interview` after major scope changes to re-confirm AC and verification plan.

## Related

- `docs/tickets/README.md` — scratchpad convention
- `agents.md` Rule G — scratchpad + wf-ac pattern
- `CLAUDE.md` — verification plan requirement + skills routing
