#!/usr/bin/env bash
# PreToolUse(Edit|Write|NotebookEdit) guard for CODEOWNERS-protected paths.
#
# Blocks edits to sensitive paths listed in .github/CODEOWNERS (auth/CORS entrypoint,
# D1 migrations, mobile auth). The human-review merge gate is temporarily suspended
# (issue #302), but tool-level guardrails still apply so agents cannot silently edit
# these paths without an explicit override.
#
# Override: set {{ENV_PREFIX}}_CODEOWNERS_OVERRIDE=1 in the session environment when a
# human has explicitly authorized the edit (e.g. issue #302 restore work).
#
# Reads the hook payload JSON on stdin; emits a PreToolUse "deny" decision when
# the target file matches a protected path. Stays silent (allows) otherwise.
# No jq dependency: parses with sed, emits JSON with printf.

input=$(cat)

# Honor explicit human override.
if [ "${{{ENV_PREFIX}}_CODEOWNERS_OVERRIDE:-}" = "1" ]; then
  exit 0
fi

# Check if CODEOWNERS gate is suspended (issue #302). The gate is suspended
# when .claude/codeowners-suspended exists. Remove the file to re-enable.
if [ -f "$(git rev-parse --show-toplevel 2>/dev/null)/.claude/codeowners-suspended" ]; then
  exit 0
fi

# Extract file_path from tool_input (Edit / Write / NotebookEdit).
file_path=$(printf '%s' "$input" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')

if [ -z "$file_path" ]; then
  # NotebookEdit may use notebook_path instead.
  file_path=$(printf '%s' "$input" | sed -n 's/.*"notebook_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
fi

if [ -z "$file_path" ]; then
  exit 0
fi

# Normalize: backslashes -> slashes, lowercase, collapse repeats.
norm=$(printf '%s' "$file_path" | tr '\\' '/' | tr 'A-Z' 'a-z' | sed 's://*:/:g')

# Strip leading absolute prefix so we match on repo-relative paths.
case "$norm" in
  *apps/api/src/worker.ts) is_protected=1 ;;
  *apps/api/migrations/*) is_protected=1 ;;
  *apps/api/migrations) is_protected=1 ;;
  *apps/mobile/src/auth/*) is_protected=1 ;;
  *apps/mobile/src/auth) is_protected=1 ;;
  *) is_protected=0 ;;
esac

if [ "$is_protected" = "1" ]; then
  printf '%s' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Edit blocked: this path is CODEOWNERS-protected (apps/api/src/worker.ts, apps/api/migrations/, apps/mobile/src/auth/). Per project policy, agents need explicit human authorization to edit these paths. If a human has authorized this edit, set {{ENV_PREFIX}}_CODEOWNERS_OVERRIDE=1 in the session and retry. See agents.md merge-gate rule 3 and issue #302."}}'
fi
