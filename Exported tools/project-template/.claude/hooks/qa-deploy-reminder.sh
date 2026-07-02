#!/usr/bin/env bash
# PostToolUse(Bash) reminder for the {{PROJECT_NAME}} workspace.
#
# Deploys here are TAG-GATED: merging a PR to main does NOT deploy. After an
# actual PR merge we remind the operator that a qa-* tag is needed to deploy
# to QA. This hook must ONLY fire when the Bash command was a `gh pr merge`
# invocation.
#
# The hook entry in settings.json keeps the native `"if": "Bash(gh pr merge *)"`
# gate (a documented hooks field that filters on permission-rule syntax). But
# that gate is NOT honored by the installed runtime (Claude Code 2.1.183) — the
# reminder fired on EVERY Bash call — so we ALSO gate here in the script. Belt
# and suspenders: on runtimes that honor `if`, the script is only invoked for
# merges anyway; on runtimes that ignore it, this script is the real gate.
#
# Reads the hook payload JSON on stdin; emits the reminder only when the
# tool_input.command is a `gh pr merge` call. Stays silent otherwise.
# No jq dependency: parses with sed, emits JSON with printf.

input=$(cat)

# Extract the "command" field from tool_input. The value-matching group
# consumes either a non-quote/non-backslash char or an escaped pair (\"），so
# embedded escaped quotes in a compound command don't truncate extraction.
command=$(printf '%s' "$input" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p')

case "$command" in
  *"gh pr merge "*|*"gh pr merge")
    printf '%s' '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"A PR just merged. Deploys here are TAG-GATED: merging to main does NOT deploy. Per the user push-to-qa preference, if this merge was a major feature/MVP or includes something the user needs to test, push a qa-* tag to deploy QA (e.g. git tag qa-<slug> <sha> && git push origin qa-<slug>), then tell the user it is on QA and ready to test."},"systemMessage":"QA reminder: merging to main does not deploy (tag-gated). Push a qa-* tag to deploy to QA if this needs testing."}'
    ;;
esac

exit 0
