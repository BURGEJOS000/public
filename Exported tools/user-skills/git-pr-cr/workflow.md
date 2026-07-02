# git-pr-cr — Workflow

Review an **open pull request** (or **merge request**) using one of the project's code-review skills. Fetch the PR from the hosting service, apply the chosen review lens (**`/cr-all`** by default), follow that CR skill's criteria and report format on the PR diff, then **approve** the PR when there are no blocking findings or **post a review comment** when there are.
## PR review discipline

- Pre-merge gate on the open PR; default lens **`/cr-all`** unless the user named another.
- Run **`/cr-security`** before merge on auth, billing, or security-sensitive infrastructure.
- Do not approve on compile-only success—require critic/review pass when risk warrants it.
- Post approve or comment on the host; deliver full findings in chat.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Fetch PR metadata and diff from the host | Force-push, merge, or close the PR |
| User names a CR lens, or **`/cr-all`** runs by default | Committing local changes |
| Review the PR change set with the selected skill | Reviewing unrelated branches with no PR |
| **Assign** the PR to the **current user** on GitHub when `gh` is available | Request-changes or dismiss reviews (unless user asks) |
| **Rename** the Cursor agent session to the related **ticket id** (harness; see step 2.6) | Renaming the session to PR number/title when a ticket id is available |
| **Approve** the PR when the review is clean | Editing PR title/body or adding labels (except assignee) |
| **Post a review comment** when findings exist | Removing assignees or reassigning to others |

## Available review lenses

[cr-all/SKILL.md](child.md#available-review-lenses) â€” see scripts/child.md for full content.

## Safety (non-negotiable)

- **Never** update git config.
- **Read-only** for local git: status, log, diff only. Do not commit or push from the workspace.
- **Host writes** per run: **assign** the PR to `@me` on GitHub when applicable (step 2.5), then **one** review outcome â€” **approve** or **comment** (step 6). Do not merge, force-push, or edit the PR title/body unless the user explicitly asks in the same message.
- Use the **host-appropriate CLI or web UI** â€” do not assume a single provider.
- **Default lens** is **`/cr-all`** when the user did not name one (see step 3).

## Workflow

[git-pr-cr/SKILL.md](child.md#workflow) — see scripts/child.md for full content.

## Failure handling

| Situation | Action |
|-----------|--------|
| No open PR for branch | Report; suggest `/cr` for local branch review |
| PR closed or draft | Note state; complete step 5; skip step 6 unless user insisted |
| Auth / CLI missing | Report; give install/auth steps; no host action (assignment and review) |
| Assignee edit fails | Report error; continue review and step 6 |
| Session rename unavailable or fails | Report reason; continue review |
| No related ticket id | Skip session rename; continue review |
| Huge diff | Same as CR skills: prioritize by risk; note files not fully read |
| Host approve/comment fails | Full chat report + error; user can post manually |

## What to return

- PR URL, number, title, base/head branches
- Related ticket id (or why not found)
- Whether the PR was assigned to the current user on GitHub (or why not)
- Whether the Cursor session was renamed to the ticket id (or why not)
- CR lens used
- Full review per that lens's format (in chat)
- **Host outcome:** approved, comment posted, or skipped (with reason)
- Actionable findings with severity (when not clean)
- Test plan for the PR change set

Do not merge or force-push unless the user explicitly asks in the same message.

## Related skills

- **wf-pr-review** â€” same review for a scratch ticket; writes **PR review findings** to `.scratch/<id>.md` and resets workflow to phase 5 when fixes are needed

## Harness (Cursor)

- **Lens:** **`/cr-all`** when the user did not name one (see step 3); no **AskQuestion** for lens choice.
- **Session name (step 2.6):** After resolving `<display-id>`, read `mcps/cursor-app-control/tools/set_session_name.json`, then **CallMcpTool** `cursor-app-control` â†’ `set_session_name` with `{ "name": "<display-id>" }`. If the tool is missing or the call fails, note **skipped** or **failed** in chat and continue. Do not prompt the user to rename manually unless they ask.
- **Fetch PR / assign / diff / review:** `gh` or host CLI via **Shell**; request `network` (and `git_write` only if the sandbox blocks unrelated git reads). Steps 2.5 and 6 **require** network.
- Details: [adapters/cursor.md](../../../adapters/cursor.md).
