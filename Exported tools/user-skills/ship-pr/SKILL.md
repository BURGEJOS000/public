---
name: ship-pr
description: >-
  Squash the current branch's commits, push, open a pull request, then run an
  automated review→fix loop (sub-agent reviews the PR, fixes are applied, re-review
  repeats until clean), and finally complete (merge) the PR. Use when the user
  invokes /ship-pr, asks to "ship" a branch, or wants the full squash → push → PR →
  review-loop → merge pipeline in one pass.
compatibility: Requires git, a host CLI (gh), network access, and sub-agent (Task/Agent) support.
metadata:
  author: AI-Tools
---

# Ship PR

Read and follow [workflow.md](workflow.md) for the full step-by-step pipeline.
Read and follow [workflow.md](workflow.md#scope) for scope, safety, and workflow.
