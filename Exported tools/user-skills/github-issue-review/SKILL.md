---
name: github-issue-review
description: >-
  Review and validate a GitHub issue: fetch details, summarize, check whether it is
  still actionable, propose a resolution plan, post that plan as an issue comment,
  and ask whether to close the issue or mark it planned. Use when the user invokes
  /github-issue-review, asks to triage or validate an issue, or wants a resolution
  plan posted on GitHub.
compatibility: Requires git (for repo context), GitHub remote, network access, and authenticated gh CLI.
metadata:
  author: AI-Tools
---

# GitHub Issue Review

Read and follow [workflow.md](workflow.md#1-resolve-which-issue-to-review) for the full workflow, scope, and safety.
