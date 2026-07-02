---
name: git-squash
description: >-
  Squash all local commits on the current branch since the merge base with the
  integration branch into a single commit. Use when the user invokes /git-squash,
  asks to squash commits, or wants one commit before /git-push or opening a PR.
compatibility: Requires git. Respects pre-commit hooks on the new commit.
metadata:
  author: AI-Tools
---

# Git Squash

Read and follow [workflow.md](workflow.md#1-establish-context) for the full workflow.
