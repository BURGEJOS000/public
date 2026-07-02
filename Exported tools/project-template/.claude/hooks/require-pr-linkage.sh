#!/usr/bin/env bash
# PreToolUse(Bash) guard enforcing the Agent work-tracking protocol's Rule A:
# every PR must be linked to an issue AND a milestone (see agents.md).
#
# Two gates, both self-contained in this script (we do NOT rely on the
# settings.json "if" field — the installed runtime does not honor it; see the
# comment in qa-deploy-reminder.sh):
#
#   1. `gh pr create …`  → DENY if the command has no `--milestone` flag.
#        Cheap, deterministic, fires before the PR exists. (Issue linkage is
#        verified authoritatively at merge time, below — a body may be passed
#        via --body-file which we cannot inspect here.)
#
#   2. `gh pr merge <n> …` → query the PR and DENY if it has no milestone, or no
#        linked issue (empty closingIssuesReferences AND no Closes/Fixes/Resolves
#        in the body). Authoritative regardless of how the PR was created.
#        Fails OPEN only when the `gh` query itself errors (don't brick a merge
#        on a network blip); fails CLOSED when data is present and missing.
#
# Reads the hook payload JSON on stdin; emits a PreToolUse "deny" decision to
# block, or stays silent (allows). No jq dependency: parse with sed, query the
# PR with `gh --json` + a small grep, emit JSON with printf.

input=$(cat)

# Extract tool_input.command. The value group consumes a non-quote/non-backslash
# char or an escaped pair (\"), so embedded escaped quotes don't truncate it.
command=$(printf '%s' "$input" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p')

# Unescape the few sequences sed leaves in (\" and \\) so flag/word matching sees
# the real command text.
cmd=$(printf '%s' "$command" | sed 's/\\"/"/g; s/\\\\/\\/g')

deny() {
  # $1 = reason text (kept on one line; no embedded double quotes).
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}' "$1"
  exit 0
}

case "$cmd" in
  *"gh pr create"*)
    # Gate 1: require an explicit --milestone on creation.
    case "$cmd" in
      *"--milestone"*) : ;;  # has a milestone flag — allow
      *)
        deny "Agent work-tracking protocol (Rule A): a PR must be linked to a milestone. Add --milestone \\\"<M>\\\" to gh pr create (matching the linked issue's milestone), and ensure the body has a Closes/Fixes/Resolves #<n> line. See agents.md."
        ;;
    esac
    ;;

  *"gh pr merge"*)
    # Gate 2: authoritative check of the live PR. Pull the PR number — the first
    # bare integer token after `gh pr merge`.
    num=$(printf '%s' "$cmd" | sed -n 's/.*gh pr merge[[:space:]]\{1,\}\([0-9]\{1,\}\).*/\1/p')
    if [ -z "$num" ]; then
      # No explicit number (e.g. merging the current branch's PR). Can't verify
      # cheaply — allow; the merge gate in agents.md still applies to the human/agent.
      exit 0
    fi

    info=$(gh pr view "$num" --repo {{REPO_SLUG}} \
            --json milestone,closingIssuesReferences,body 2>/dev/null)
    if [ -z "$info" ]; then
      # gh query failed (network/auth) — fail OPEN so a blip can't brick a merge.
      exit 0
    fi

    # milestone present iff "milestone":{...} (an object), not null.
    has_milestone=$(printf '%s' "$info" | grep -o '"milestone":[[:space:]]*{' | head -n1)
    # linked issue via the API's closingIssuesReferences (non-empty array)…
    has_ref=$(printf '%s' "$info" | grep -o '"closingIssuesReferences":[[:space:]]*\[[[:space:]]*{' | head -n1)
    # …or a Closes/Fixes/Resolves #<n> in the body (case-insensitive).
    has_kw=$(printf '%s' "$info" | grep -iEo '(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+' | head -n1)

    if [ -z "$has_milestone" ]; then
      deny "Agent work-tracking protocol (Rule A): PR #${num} has no milestone, so it is not mergeable. Set it first: gh pr edit ${num} --milestone \\\"<M>\\\" (match the linked issue). See agents.md merge gate rule 1."
    fi
    if [ -z "$has_ref" ] && [ -z "$has_kw" ]; then
      deny "Agent work-tracking protocol (Rule A): PR #${num} is not linked to an issue, so it is not mergeable. Add a Closes/Fixes/Resolves #<n> line to the PR body (gh pr edit ${num} --body …). See agents.md merge gate rule 1."
    fi
    ;;
esac

exit 0
