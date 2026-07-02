# GitHub Issue List - Workflow

List open GitHub issues for the repository tied to the current workspace, or
for a repo the user names explicitly.

## Triage discipline

- Use a fast, low-cost model for listing and summarizing.
- Return compact summaries; do not dump full issue bodies into chat.
- Synthesize counts, labels, assignees, and recency rather than narrating every
  field.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Open issues for the detected GitHub repo | Creating, closing, or editing issues |
| Optional filters such as label, assignee, milestone, and search | Issues on non-GitHub hosts |
| Pagination when the user wants the complete set | Closed issues unless requested |

## Safety (non-negotiable)

- Keep this skill read-only for GitHub.
- Do not update git config.
- Do not run this workflow unless the user invoked this skill or explicitly
  asked for open GitHub issues in the same message.
- Read [../shared-workflow.md](../shared-workflow.md#common-github-rules) and
  follow those shared GitHub rules first.

## Workflow

### 1. Run the script

Use the skill script as the default execution path:

```bash
python skills/github/github-issue-list/scripts/list_issues.py
```

The script handles:

- repo detection from the current git remote, or `--repo owner/repo`
- `gh auth status` preflight
- filter translation to `gh issue list`
- JSON parsing, sorting, and compact summaries
- markdown, text, or JSON output

Optional filters:

| Filter | Flag |
|--------|------|
| Label | `--label "name"` |
| Assignee | `--assignee @me` or `--assignee username` |
| Author | `--author username` |
| Milestone | `--milestone "title"` |
| Search | `--search "query"` |

Common examples:

```bash
python skills/github/github-issue-list/scripts/list_issues.py --repo owner/repo
python skills/github/github-issue-list/scripts/list_issues.py --label bug --sort updated
python skills/github/github-issue-list/scripts/list_issues.py --assignee @me --format json
```

Increase `--limit` when the user explicitly wants a larger slice. Prefer the
script over hand-assembling `gh` commands unless you are debugging the script.

### 2. Present results

Default output should be markdown, sorted by issue number unless `--sort updated`
was requested.

If there are no open issues, say so clearly and name the repo queried.

If issues exist, return a compact table:

| # | Title | Labels | Assignees | Updated |
|---|-------|--------|-----------|---------|
| 42 | ... | `bug` | @user | 2026-05-01 |

Also include:

- Repo: `owner/repo`
- Count: total open issues returned
- Issues URL: `https://github.com/owner/repo/issues`
- Links: each title should link to the issue URL from the JSON response

Add a short summary only when it helps, such as label breakdown, stale issues,
or unassigned count. If the list is very long, show the most relevant slice and
state how many additional open issues exist.

### 3. Fallback path

If the script fails, debug the same prerequisites explicitly:

- [../shared-workflow.md](../shared-workflow.md#resolve-repo-context)
- [../shared-workflow.md](../shared-workflow.md#verify-gh-access)

Then reproduce the failing command directly with `gh issue list` to isolate
whether the problem is repo detection, authentication, filtering, or formatting.

## Failure handling

Start with [../shared-workflow.md](../shared-workflow.md#common-failure-handling).

Additional case:

| Situation | Action |
|-----------|--------|
| Requested filters return zero matches | Report that the repo has open issues, but none matched the requested filters |
| Script error | Report the failing step and fall back to direct `gh issue list` debugging |

## What to return

- Repository name (`owner/repo`)
- Count of open issues
- Table or structured list with number, title, labels, assignees, and updated date
- Link to the repository issues page

Do not create or modify issues unless the user explicitly asks in the same
message.
