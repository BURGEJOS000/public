# Ship PR — Workflow

Run from the repo / worktree containing the feature branch. Stop and report at any
"stop" condition rather than forcing progress.

## 1. Establish context

Run in parallel where possible:

- `git branch --show-current` — confirm it is **not** the default branch.
- `git fetch origin <default> --quiet` then `git log origin/<default>..HEAD --oneline`
  — the real, unmerged work. If empty, there is nothing to ship → stop.
- `git status --short` — detect uncommitted changes.
- `gh pr list --head <branch> --state open --json number,url` — is a PR already open?
- `gh pr view --json number,state,url` — note any **merged** PR on this branch (do not reuse it).

**Scope gate:** if `git status --short` shows uncommitted changes that are not
obviously part of this branch's purpose, **ask the user** whether to (a) include them
in the squash, (b) stash them aside, or (c) leave them untouched and ship only the
committed work. Do not fold unrelated WIP into the shipped commit by default.

## 2. Squash

- Compute `merge-base origin/<default> HEAD`.
- If ≥ 2 commits since merge-base: `git reset --soft <merge-base>` then
  `git commit` with a message synthesized from the existing subjects/bodies.
- If exactly 1 commit: skip squashing.
- Respect hooks. Never interactive-rebase; soft reset only.

## 3. Push

- First push: `git push -u origin <branch>`.
- If the squash rewrote already-pushed history, a normal push will be rejected.
  Force-push **only** with explicit user consent: `git push --force-with-lease`.
  Warn before force-pushing history behind an open PR.

## 4. Open (or reuse) the PR

- If an open PR exists for the branch → reuse it (capture number + URL).
- Otherwise `gh pr create --base <default> --fill` (or with a synthesized title/body
  from the squashed commit). Capture the PR number and URL.

## 5. Review → fix loop

Iterate up to **MAX_ITERS** (default 5):

1. **Review.** Spawn a review sub-agent (Agent tool, e.g. `general-purpose` or a CR
   agent) pointed at the PR. Instruct it to fetch the diff
   (`gh pr diff <number>`) and metadata, apply a thorough review (the `cr-all` lens:
   correctness, security, senior design, performance, readability), and **return
   structured findings**: a list of issues each with file, line/area, severity, and a
   concrete fix — plus an explicit `clean: true/false` verdict. Tell it its final
   message is the data you consume, not a human-facing note.
2. **Decide.** If the agent reports `clean: true` / no actionable findings → exit loop,
   go to step 6.
3. **Fix.** Apply the findings in the working tree (yourself, or via a fix sub-agent).
   Make focused commits. Keep the branch to one logical commit if the user wanted a
   clean history (re-squash before final push, or commit incrementally then squash).
4. **Push.** Push the fixes to the PR branch (normal push; force-with-lease only if you
   re-squashed and the user consented to history rewrite).
5. Loop back to review.

If findings still remain after MAX_ITERS, **stop**: report the outstanding findings and
hand control back to the user. Do not loop indefinitely.

## 6. Pre-merge checks

- `gh pr checks <number>` — required checks must pass (or be absent). If failing → stop,
  report, do not merge.
- `gh pr view <number> --json mergeable,mergeStateStatus,reviewDecision` — must be
  mergeable and not blocked by requested changes.

## 7. Complete

- Merge with the repo's preferred method (default `gh pr merge <number> --squash --delete-branch`,
  unless the project convention differs). 
- Confirm the merge landed; report the merge commit and that the branch was deleted (if applicable).
- If a tracker issue is linked, optionally close it with a comment referencing the PR.

## Return

Summarize: squash result, PR URL, each review iteration (findings → fixed), final clean
verdict, check status, and the merge outcome (or why completion was withheld).

End-to-end "ship it" pipeline for the branch checked out in the current working
directory: **squash → push → open PR → review/fix loop → complete**. Composes the
existing `git-squash`, `git-push`, `git-pr`, and `git-pr-complete` behaviors and
adds an automated review loop driven by a code-review sub-agent.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Squash `merge-base..HEAD` into one commit | Squashing `main`/`master`/default branch |
| Push the squashed branch (set upstream on first push) | Pushing unrelated WIP without consent |
| Open a PR vs the default branch (or reuse an open one) | Changing base branch after create |
| Loop: review PR via sub-agent → apply fixes → push → re-review until clean | Inventing review findings; rubber-stamping |
| Complete (merge) the PR once review is clean and checks pass | Merging with failing required checks |

## Safety (non-negotiable)

- **Confirm scope before squashing** when the working tree has uncommitted changes
  unrelated to the branch's purpose — do not silently fold WIP into the shipped commit.
- **Never** update git config; **never** skip hooks (`--no-verify`, etc.) unless the
  user explicitly asks.
- **Squash via soft reset only** (`reset --soft` + `commit`); never interactive rebase.
- **Force-push only** when the user explicitly accepts it (e.g. squash rewrote already
  -pushed history); warn before force-pushing anything that feeds an open PR.
- **Never** merge a PR with failing required checks, unresolved requested changes, or a
  non-mergeable state. Stop and report instead.
- **Bound the loop.** Cap review↔fix iterations (default 5). If findings persist after
  the cap, stop and hand back a summary rather than looping forever.
- Only run this pipeline when the user invoked the skill or explicitly asked for it in
  the same message.

## Workflow


## Failure handling

| Situation | Action |
|-----------|--------|
| Uncommitted unrelated changes present | Ask whether to include, stash, or ignore before squashing. |
| Branch already has a merged PR | Treat remaining `origin/main..HEAD` commits as new work; open a **new** PR. Don't reuse the merged one. |
| Open PR already exists for branch | Reuse it; push fixes to it rather than creating a duplicate. |
| Review sub-agent returns no actionable findings | Loop is done — proceed to checks + complete. |
| Findings persist after max iterations | Stop; report remaining findings and let the user decide. |
| Required checks failing / PR not mergeable | Do not merge; report status and stop. |

## What to return

- Squash result: commits squashed, new commit hash + subject
- PR URL, base/head branches, whether a new push was needed
- Per-iteration review summary (findings found → fixed)
- Final review verdict (clean) and check status
- Merge result (merged commit / method) or the reason completion was withheld

## Relation to other skills

| Order | Skill / behavior |
|-------|------------------|
| 1 | `git-squash` — one local commit on the feature branch |
| 2 | `git-push` — publish (or force-push only on explicit consent) |
| 3 | `git-pr` — open the PR |
| 4 | review→fix loop — sub-agent review (`cr-all` lens) + `cr-fix`-style remediation |
| 5 | `git-pr-complete` — merge once clean and mergeable |

This skill orchestrates all of the above; defer to each underlying skill's safety rules.
