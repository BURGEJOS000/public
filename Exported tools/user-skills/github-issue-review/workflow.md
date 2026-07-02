# GitHub Issue Review - Workflow

Triage one GitHub issue: validate whether it is still worth doing, summarize
it for the user, draft or post a resolution-plan comment, and then help the
user choose whether to close it or keep it planned.

## Issue review discipline

- Use a stronger model when the issue scope, architecture, or ownership is
  unclear.
- Ask clarifying questions until the issue can be evaluated confidently.
- Bootstrap scratch summary or implementation planning from the issue text when
  follow-on work is likely.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| One issue by number, URL, or current context | Bulk triage of all open issues |
| Validation against repo context, duplicates, and freshness | Implementing the fix in code |
| Drafting and optionally posting a plan comment with `gh` | Editing title, assignees, milestone, or body without confirmation |
| User-chosen disposition: close, planned, or no change | Non-GitHub issue trackers |

## Safety (non-negotiable)

- Do not close, reopen, label, or comment until the user has seen the summary
  and approved both the comment action and the issue disposition, unless they
  already approved both in the same message.
- Do not update git config.
- Do not run this workflow unless the user invoked this skill or explicitly
  asked to review or triage a GitHub issue in the same message.
- Prefer minimal host writes: one plan comment, then the chosen disposition.
- Read [../shared-workflow.md](../shared-workflow.md#common-github-rules) and
  follow those shared GitHub rules first.

## Workflow

### 1. Resolve which issue to review

Read and follow:

- [../shared-workflow.md](../shared-workflow.md#resolve-repo-context)
- [../shared-workflow.md](../shared-workflow.md#verify-gh-access)

Issue-specific resolution rules:

| User input | Action |
|------------|--------|
| Issue URL | Parse `owner/repo` and issue number |
| Issue number only | Use the current repo plus that issue number |
| `owner/repo#N` | Pass `--repo owner/repo` and number `N` |
| No clear issue reference | Ask for the issue number or URL |

### 2. Fetch issue data

Fetch the issue details:

```bash
gh issue view <number> --json number,title,body,url,state,labels,assignees,author,createdAt,updatedAt,comments,milestone,projectItems
```

If the repo was provided explicitly:

```bash
gh issue view <number> --repo owner/repo --json number,title,body,url,state,labels,assignees,author,createdAt,updatedAt,comments,milestone,projectItems
```

When validation needs more context, also fetch nearby issues and PRs:

```bash
gh issue list --repo owner/repo --state open --limit 30 --search "in:title <keywords-from-title>" --json number,title,url,state
gh pr list --repo owner/repo --state open --limit 20 --search "<keywords-from-title>" --json number,title,url,state
```

Read linked PRs or commits mentioned in the issue body and comments. Search the
workspace for related code paths when the issue maps to this repository's code
or skills.

### 3. Validate the issue

Produce an explicit validation verdict and cite evidence:

| Verdict | Meaning |
|---------|---------|
| Actionable | Clear problem or request, with enough detail to plan work |
| Needs info | Direction is valid, but repro, logs, or acceptance criteria are missing |
| Duplicate | Another issue or PR already covers the same work |
| Already resolved | Fixed, superseded, or no longer relevant |
| Out of scope | Wrong repo, support request, or wrong tracker |
| Not actionable | Cannot be addressed usefully from this repo |

Checks to run:

- Clarity: can a contributor understand what done looks like?
- Repro or evidence: bugs should have steps, logs, screenshots, or error text.
- Duplication: compare against similar issues and open PRs from step 2.
- Freshness: does the request still fit the current catalog and code?
- Risk: call out security, data loss, or migration risk explicitly.

If the issue is already closed, still validate whether that closure looks
correct and say whether it should stay closed or be reopened.

### 4. Summarize for the user

Before posting anything, return a compact structured summary:

```markdown
## Issue summary
- **Issue:** [#N Title](url)
- **Repo:** owner/repo
- **State:** open | closed
- **Author / updated:** @author / YYYY-MM-DD
- **Labels / assignees:** ...

### What it is asking for
(2-4 sentences in plain language)

### Validation
- **Verdict:** Actionable | Needs info | Duplicate | ...
- **Why:** evidence bullets, including links to duplicates or PRs when relevant

### Suggested resolution plan
1. Investigate ...
2. Change ...
3. Test ...
4. Document or roll out ...
```

Keep the plan proportional to the issue size.

### 5. Draft the GitHub comment

Prepare the exact markdown that would be posted:

```markdown
## Triage summary

**Verdict:** <verdict>

### Summary
<1-3 sentences>

### Suggested resolution plan
1. ...
2. ...
3. ...

### Notes
- <duplicates, risks, or questions for the author>

---
*Posted via automated issue review. Disposition (close / planned) pending maintainer decision.*
```

Show the exact comment body to the user unless they already told you to post it
in the same message.

### 6. Confirm disposition and post

If the user approves posting, comment with:

```bash
gh issue comment <number> --repo owner/repo --body-file -
```

Use stdin or a temp file for the markdown body.

Then confirm disposition:

- Close: use for duplicate, not planned, or already resolved issues.
- Mark planned: keep it open and add the repo's usual signal when one exists.
- No change: leave the issue state alone after the summary or comment.

If closing:

```bash
gh issue close <number> --repo owner/repo --comment "Closing per triage: <one-line reason>"
```

Use the appropriate GitHub close reason for the repo's policy, and use
`completed` only when the work is actually finished.

If marking planned, prefer an existing repo convention such as a `planned`
label:

```bash
gh issue edit <number> --repo owner/repo --add-label "planned"
```

If no label or project status exists, leave the issue open and treat the posted
plan comment as the planning record.

Do not close and mark planned in the same turn unless the user explicitly asks
for that unusual workflow.

### 7. Final reply to the user

Return:

- Issue link and verdict
- Whether the comment was posted
- Disposition taken: closed, planned, or unchanged
- Next steps for the user, such as answering open questions or implementing the plan

## Failure handling

Start with [../shared-workflow.md](../shared-workflow.md#common-failure-handling).

Additional cases:

| Situation | Action |
|-----------|--------|
| Issue not found | Report it and verify repo plus issue number |
| User declines comment or disposition | Stop with no GitHub writes |
| Permission denied on comment or close | Report that triage write access is required |

## What to return

- Issue URL, number, title, and state
- Validation verdict with rationale
- Resolution plan in chat, and on GitHub if posted
- The user's chosen disposition and what was executed
- Links to duplicates or related PRs when relevant

Do not implement code, commit, or open a PR unless the user asks separately.
