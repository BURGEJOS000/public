---
name: git-pr-cr
description: >-
  Review a pull request or merge request on the repo host using a code-review lens
  (defaults to cr-all; override with cr, cr-junior, cr-security, cr-senior, or
  cr-performance).   Fetches the PR diff and metadata, assigns the PR to the current user on GitHub
  when applicable, renames the active session to the related ticket id when the
  harness supports it, runs that CR skill, then approves the PR when clean or posts
  a review comment with findings.
  Use when the user invokes /git-pr-cr, asks to review a PR/MR, or wants feedback
  on an open pull request.
compatibility: Requires git, network access to the remote, and a host CLI or web access for PRs.
metadata:
  author: AI-Tools
---

# Git PR CR

