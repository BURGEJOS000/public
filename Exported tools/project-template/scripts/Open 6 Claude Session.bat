@echo off
REM ===========================================================================
REM  Open 6 interactive Claude Code sessions, each in its own terminal window,
REM  with Remote Control enabled and permissions bypassed. Every session is
REM  named "open" in the Remote Control picker (via --name). Close a window to
REM  end that session.
REM ===========================================================================
cd /d {{WORKTREE_ROOT}}
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Opus - Open" --model opus --effort medium
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Opus - Open" --model opus --effort medium
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Sonnet - Open" --model sonnet --effort medium
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Sonnet - Open" --model sonnet --effort medium
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Sonnet - Open" --model sonnet --effort medium
start cmd /k claude --permission-mode bypassPermissions --remote-control --name "Sonnet - Open" --model sonnet --effort medium