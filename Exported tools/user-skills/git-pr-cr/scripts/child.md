# Child skills extracted from git-pr-cr

## Child skills

| Skill | Path |
|-------|------|
| cr-all | [SKILL.md](../../../code-review/cr-all/SKILL.md) |
| cr | [SKILL.md](../../../code-review/cr/SKILL.md) |
| cr-security | [SKILL.md](../../../code-review/cr-security/SKILL.md) |
| cr-senior | [SKILL.md](../../../code-review/cr-senior/SKILL.md) |
| cr-junior | [SKILL.md](../../../code-review/cr-junior/SKILL.md) |
| cr-performance | [SKILL.md](../../../code-review/cr-performance/SKILL.md) |

## Extracted: Available review lenses (available-review-lenses)


| Lens | Invoke | Skill file (canonical) |
|------|--------|-------------------------|
| General correctness | `/cr` | [cr/SKILL.md](../../code-review/cr/SKILL.md) |
| Junior readability | `/cr-junior` | [cr-junior/SKILL.md](../../code-review/cr-junior/SKILL.md) |
| Security | `/cr-security` | [cr-security/SKILL.md](../../code-review/cr-security/SKILL.md) |
| Senior engineering | `/cr-senior` | [cr-senior/SKILL.md](../../code-review/cr-senior/SKILL.md) |
| Performance | `/cr-performance` | [cr-performance/SKILL.md](../../code-review/cr-performance/SKILL.md) |
| All lenses (combined) | `/cr-all` | [cr-all/SKILL.md](../../code-review/cr-all/SKILL.md) |

If installed under `.cursor/skills/`, read the same skill names there. Prefer canonical paths under `skills/code-review/` when both exist.


## Extracted: Workflow (workflow)


### 1. Resolve which PR to review

From the workspace (or active worktree) root:

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git remote -v
```

Determine the target PR:

| User input | Action |
|------------|--------|
| PR URL | Parse number and repo from URL |
| PR number (e.g. `42`) | Use with current repo's remote |
| Branch name | Find open PR for that head branch |
| No input | Use current branch; find its open PR |
| "This PR" / current context | Same as current branch |

If multiple open PRs match, list them and ask which one.

If no open PR exists for the branch, stop and report; offer `/cr` for local branch review instead.

### 2. Detect hosting and fetch PR data

```bash
git remote get-url <remote>
```

Identify the hosting service from the remote URL. Discover an installed, authenticated CLI for that host (check `PATH` and auth). **GitHub:** prefer `gh`. Other hosts: use their documented CLI or API.

Fetch in parallel where possible:

**GitHub (`gh`) examples:**

```bash
gh pr view <number-or-branch> --json number,title,body,url,baseRefName,headRefName,commits,files,additions,deletions,changedFiles,author,assignees,isDraft,state,closingIssuesReferences
gh pr diff <number-or-branch>
```

For current branch with no number:

```bash
gh pr view --json number,title,body,url,baseRefName,headRefName,commits,files,assignees,isDraft,state,closingIssuesReferences
gh pr diff
```

Record for the review header:

- PR number, title, URL
- Base and head branches
- Commit subjects
- File list and diff
- Draft / state (if draft or not open, see step 6)

**Web fallback** (no CLI or auth failure): fetch the PR compare/diff page or API if available; if impossible, stop with a clear auth/install message. Do not silently fall back to local `git diff` unless the user agrees — that may not match the remote PR.

### 2.5 Assign PR to current user (GitHub)

Run after step 2 when the host is **GitHub** and `gh auth status` succeeds. Skip on other hosts (note in chat; no equivalent command required). If assignment fails, report the error and **continue** the review — do not abort.

| Condition | Action |
|-----------|--------|
| Not GitHub or `gh` missing / not authenticated | Skip; note in chat |
| PR **closed** or **merged** | Skip assignee edit |
| Current user already in `assignees` | Skip edit; report already assigned |
| Open PR | Add `@me` as assignee |

```bash
gh api user -q .login
gh pr view <number-or-branch> --json assignees -q '.assignees[].login'
# If login not in assignees:
gh pr edit <number-or-branch> --add-assignee @me
```

Use `--repo owner/repo` when the PR is not in the default repository.

### 2.6 Set session name to related ticket id (Cursor)

Run after step 2 (and step 2.5 when applicable). **Portable skill:** resolve the ticket id below; **Cursor harness** applies it via MCP (see [Harness (Cursor)](#harness-cursor)). If the harness cannot rename the session, report **skipped** and continue the review — do not abort.

**Resolve `<display-id>`** (first confident match):

| Priority | Source | Action |
|----------|--------|--------|
| 1 | User message | Ticket id in the invocation (e.g. `PROJ-123`, `#42`, `github:owner/repo#42`) — use as given |
| 2 | Scratch | Under repo root, `.scratch/<slug>.md` whose **Log** / **Links** mention this PR or whose branch matches `headRefName` — use scratch **Identifier** |
| 3 | Branch | `headRefName`: leading segment before the first `-` when it looks like a work-item key (`proj-123`, `github-42`, `eng-9`) — prefer scratch-style **display** form (`PROJ-123`, `#42`) when inferring from slug |
| 4 | PR title | Jira-style `[A-Z]+-\d+` or GitHub `#\d+` in the title |
| 5 | Linked issues (GitHub) | `closingIssuesReferences` from step 2 — if exactly one issue, use `#<number>`; if several, prefer the issue that matches branch/title/scratch |
| 6 | PR body | Issue numbers after closing keywords (`fixes`, `closes`, `resolves`, …) — same preference as row 5 |

If no ticket id is found, skip session rename and note **Ticket:** not found in the step-5 header.

**Session title:** set to **`<display-id>`** only (not PR number, branch slug, or PR title). Do not overwrite an already-matching session name.

### 3. Choose the CR lens

**If the user named a lens** in the same message (e.g. `/git-pr-cr cr-security`, "review PR #12 with security"), use that lens.

**Otherwise, use `/cr-all`** (full multi-lens review). Do **not** prompt for lens choice.

To pick a different lens on a later run, name it in the invocation (e.g. `/git-pr-cr cr-security`).

### 4. Run the selected CR skill

Read the chosen skill file from the table above and follow its workflow and report format.

**Adapt git context for PR review:**

- **Scope:** the PR diff from step 2 (`gh pr diff` or host equivalent), not a fresh local triple-dot unless the PR diff is unavailable and the user approved local fallback.
- **Base / head:** use PR `baseRefName` and `headRefName` in the report header.
- **Commits:** use commit subjects from PR metadata or `gh pr view` JSON.
- **Safety:** do not commit, push, or change local git config.

For **`cr-all`:** follow [cr-all/SKILL.md](../../code-review/cr-all/SKILL.md) — one shared PR diff, all five lenses, combined report.

For a **single lens:** apply only that skill's criteria and output structure. Do not duplicate another lens's focus.

Read surrounding repo context when the diff alone is insufficient (call sites, types, tests in the workspace).

### 5. Report in chat

Start the review with PR context:

```markdown
```

## References

- **cr**: `skills\code-review\cr`
- **cr-junior**: `skills\code-review\cr-junior`
- **cr-security**: `skills\code-review\cr-security`
- **cr-senior**: `skills\code-review\cr-senior`
- **cr-performance**: `skills\code-review\cr-performance`
- **cr-all**: `skills\code-review\cr-all`
