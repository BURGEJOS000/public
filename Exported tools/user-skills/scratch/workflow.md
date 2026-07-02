# Scratch — Workflow

## Session discipline

- **Persist durable state outside chat**—Summary, Plan, AC, and Log live in `.scratch/<id>.md`.
- **Session chaining** — discovery → planning → execution; pass only artifacts forward between sessions.
- New unrelated task → new scratch file and preferably a fresh chat session.
- When new facts surface during work, write them to scratch immediately—do not rely on chat memory alone.

### 1. Resolve identifier

| User input | Action |
|------------|--------|
| Id in message (e.g. `PROJ-123`, `#42`, URL) | Parse display id and slug |
| No id | List `.scratch/*.md` (newest `Updated` or mtime first, cap at 10); ask which to open or request an id |
| "continue" / "resume" with recent context | Reuse the id from the current chat or the most recently updated scratch file |

### 2. Open or create scratchpad

```bash
# from workspace / repo root
git rev-parse --show-toplevel 2>/dev/null || pwd
ls -la .scratch 2>/dev/null || true
```

- If `.scratch/<slug>.md` **exists**: read the **entire file** before other work.
- If **missing**: create `.scratch/` and the file from the template; set **Created** and **Updated** to today (ISO-8601).

### 3. Bootstrap context (optional)

| Tracker | When | Action |
|---------|------|--------|
| GitHub | Slug or id looks like an issue number or `github` URL | `gh issue view <N> --json title,body,url,state` (add `--repo owner/repo` if needed) |
| Jira / Linear / other | User pasted text or URL | Summarize into **Summary**; add **Links** |
| None | User only gave an id | Leave **Summary** as "TBD" and ask for a one-line goal if unclear |

Do not fail the skill if `gh` is unavailable; proceed with an empty or user-provided summary.

### 4. Use scratchpad during work

- Treat **Summary**, **Plan**, and recent **Log** entries as authoritative context for this ticket.
- When the user asks for code changes, reviews, or commits related to this id, prefer reading the scratch file again if the conversation is long or ambiguous.

### 5. Append after meaningful progress

At the end of a `/scratch` invocation—or after completing a substantial subtask the user tied to this id—append under **Log**:

```markdown
### <ISO-8601 date> <title>

- <outcome>
- <files touched, PR branch, decisions>
```

Then update the **Updated** field in the table and **Status** if appropriate (`in progress`, `blocked`, `done`).

Keep entries concise; link to PRs or commits by hash/URL when known.

### 6. Return to the user

- Path to the scratch file (relative to repo root).
- One-line **Status** and the latest log entry.
- What you did this turn and suggested next step.
- Remind them they can invoke `/scratch <id>` again to continue with the same file.

Maintain a **single markdown scratchpad per work-item identifier** under `.scratch/` at the workspace (or git repo) root. Read it at the start of `/scratch` and related work; append to it when you finish meaningful steps so later turns have durable context.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Create, read, and append `.scratch/<slug>.md` for a user-supplied id | Committing scratch files (offer `/git-commit` separately) |
| Normalize ids to safe filenames; bootstrap from GitHub via `gh` when applicable | Mandatory integration with Jira/Linear/etc. (optional manual paste only) |
| Load scratch content into context for the current task | Deleting scratch files without explicit user request |
| List existing scratchpads when id is omitted | Storing secrets, tokens, or credentials in scratch files |

## Safety (non-negotiable)

- **Never** update git config.
- **Do not** write API keys, passwords, session tokens, or private keys into scratch files. Redact or summarize sensitive values.
- **Do not** delete `.scratch/` or scratch files unless the user explicitly asks.
- Prefer **append-only** updates to the **Log** section; edit **Summary** or **Status** when facts change, not to erase history.
- If `.scratch/` is missing, create it. Recommend adding `.scratch/` to the project `.gitignore` when the user wants scratchpads to stay local (do not modify `.gitignore` unless they ask).

## Paths and naming

**Root directory** (first match wins):

1. `git rev-parse --show-toplevel` when inside a git repo.
2. Otherwise the Cursor/workspace root.

**Scratch directory:** `<root>/.scratch/`

**Filename:** `<slug>.md` where `<slug>` is the identifier normalized:

| Input examples | Slug |
|----------------|------|
| `PROJ-123`, `jira:PROJ-123` | `proj-123` |
| `#42`, `GH-42`, `github:owner/repo#42` | `github-42` or `github-owner-repo-42` if repo disambiguation is needed |
| `linear-ENG-9` | `linear-eng-9` |
| Arbitrary label `hotfix-login` | `hotfix-login` |

Rules: lowercase; replace spaces and `/` with `-`; strip `#`; keep only `[a-z0-9._-]`; collapse repeated `-`. If two different ids would collide, include tracker prefix in the slug (e.g. `jira-proj-123` vs `github-42`).

**Active scratch file:** `.scratch/<slug>.md`

## Scratch file template

Create new files with this structure (fill placeholders; omit optional sections if unknown):

```markdown
# <DISPLAY_ID>

| Field | Value |
|-------|-------|
| Identifier | <original id as user gave it> |
| Tracker | jira \| github \| linear \| other |
| Repo | <owner/repo or path if known> |
| Status | open |
| Created | <ISO-8601 date> |
| Updated | <ISO-8601 date> |

## Summary

<One short paragraph: goal or pasted issue description. Put testable outcomes in **Acceptance criteria** (use `/wf-ac` to confirm) and implementation steps in **Plan** (use `/wf-plan`).>

## Acceptance criteria

- [ ] <testable criterion — confirm with /wf-ac>

## Links

- <issue URL if known>

## Plan

- [ ] <optional checklist — fill with /wf-plan; execute with /wf-implement>

## Log

### <ISO-8601 date> <short title>

- <bullet: what was done, decided, or discovered>
```

## Workflow

## Listing scratchpads

When no id is provided and multiple files exist:

```bash
ls -lt .scratch/*.md 2>/dev/null | head -10
```

Show each file's **Identifier** (from front table or `#` heading) and **Updated** if parseable.

## What to return

- Scratch path: `.scratch/<slug>.md`
- Identifier and status
- Whether the file was created or updated this turn
- Brief digest of **Summary** + last log entry (not the full file unless asked)

## Examples

```text
/scratch PROJ-123
/scratch #42
/scratch https://github.com/org/repo/issues/42
/scratch
```

After `/scratch PROJ-123`, the agent works on a fix, then appends a log entry noting the branch and tests run. A later chat `/scratch PROJ-123` reloads the same file for full context.

## Related skills

- **wf-status** — scratch + PR progress snapshot; appends status **Log** for the ticket
- **wf-review** — synthesize scratch with GitHub and other linked sources into one ticket brief; appends review **Log**
- **wf-ac** — confirm acceptance criteria in the scratch file
- **wf-plan** — draft and approve an implementation plan in **Plan**
- **wf-implement** — execute the approved **Plan** and update progress in scratch
