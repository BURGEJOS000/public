---
name: git-worktree-create
description: >-
  Create a linked git worktree and feature branch for a ticket or issue id
  (Jira key, GitHub issue, etc.), based on the latest integration branch. Use
  when the user invokes /git-worktree-create, asks for a worktree for a ticket,
  or wants a separate checkout to work on an issue in parallel.
compatibility: >-
  Requires git. Network access needed to fetch the integration branch. Optional
  harness integration for post-create workspace focus (e.g. move_agent_to_root).
metadata:
  author: AI-Tools
---

# Git Worktree Create

