# Milestone Status — Workflow

Render a one-shot project dashboard from GitHub for the maintainer: where each
milestone stands, how many issues and PRs are open vs closed, and exactly which
items need a human's direct action.

## What it reports

| Section | Contents |
|---------|----------|
| **Milestones** | Every milestone (open + closed), a progress bar, percent complete, and `closed/total` issue counts. |
| **Totals** | Repo-wide issues open vs closed, and PRs open vs closed (counted via the search API so they are not capped by `gh pr list`'s default page size). |
| **Needs your attention — PRs** | Open, non-draft PRs that are stuck: merge conflict (`mergeable=CONFLICTING`), `reviewDecision=CHANGES_REQUESTED`, or any failed status check. |
| **Needs your attention — Issues** | Open issues that are human-only: milestone sign-off / close-out gates (matched by title) and anything labeled `blocked:human`. |

## Workflow

### 1. Run the script

```powershell
& "$HOME/.claude/skills/milestone-status/scripts/milestone-status.ps1"
```

It prints the full dashboard to the terminal. No arguments are required.

### 2. Optional parameters

| Param | Default | Purpose |
|-------|---------|---------|
| `-Repo` | `{{REPO_SLUG}}` | Target `owner/name` repo. |
| `-SignoffMatch` | `Milestone sign-off` | Title substring that marks a human-only close gate. |
| `-HumanLabels` | `blocked:human` | One or more labels that flag an issue as needing a human. |

Example — point at a different repo and treat a second label as human-only:

```powershell
& "$HOME/.claude/skills/milestone-status/scripts/milestone-status.ps1" `
    -Repo 'owner/other-repo' -HumanLabels 'blocked:human','needs-decision'
```

### 3. Relay the result

Summarize the dashboard for the user, leading with the closing `Summary:` line
(count of stuck PRs and human-only issues). Surface anything in the
**Needs your attention** sections explicitly — those are the actionable items.

## Notes

- The script is read-only: it only queries GitHub via `gh` and writes nothing.
- Counts come from `search/issues` `total_count`, so they reflect the true repo
  totals rather than a single page of results.
- Progress-bar and status glyphs are built from char codes at runtime; the
  script source stays ASCII-only (PS 5.1 mangles non-ASCII no-BOM files).
- If `gh` is not authenticated the script throws on the first call — run
  `gh auth status` to confirm before reporting a failure to the user.
