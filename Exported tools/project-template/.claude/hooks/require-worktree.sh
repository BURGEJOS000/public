#!/usr/bin/env bash
# PreToolUse(Edit|Write|NotebookEdit) guard for the {{PROJECT_NAME}} workspace.
#
# {{WORKTREE_ROOT}} is only a *container* for the repo's git worktrees
# (main, feature branches). Per CLAUDE.md, any code change must be made inside a
# worktree. This hook blocks Edit/Write/NotebookEdit whenever the session's cwd
# is the container root itself (i.e. not inside a worktree).
#
# Reads the hook payload JSON on stdin; emits a PreToolUse "deny" decision when
# the cwd resolves to the workspace root. Stays silent (allows) otherwise.
# No jq dependency: parses with sed, emits JSON with printf.

input=$(cat)

# Extract the "cwd" field from the payload.
cwd=$(printf '%s' "$input" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')

# Normalize: backslashes -> slashes, lowercase, collapse repeats, strip trailing slash.
norm=$(printf '%s' "$cwd" | tr '\\' '/' | tr 'A-Z' 'a-z' | sed 's://*:/:g; s:/*$::')

if [ "$norm" = "{{WORKTREE_ROOT_LOWER}}" ]; then
  printf '%s' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"This session is in the {{PROJECT_NAME}} workspace root, not a git worktree. Per project policy, code changes must happen inside a worktree. Create or enter one first (run /git-worktree-create, or cd into an existing worktree such as main), then retry the edit."}}'
fi
