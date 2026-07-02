---
name: refactor-skill
description: >-
  Refactor an existing skill by extracting inlined child-skill content into
  child.md files and replacing blocks with relative links. Use when a SKILL.md
  grows beyond ~200 lines or the user asks to refactor/extract/slim a skill.
  Uses Python scripts under scripts/ for deterministic analysis and edits.
  Never puts code in .md files.
compatibility: Requires Python 3.10+. Works on the local clone of skills/.
metadata:
  author: AI-Tools
---

# Refactor Skill

Read and follow [scripts/child.md](scripts/child.md#extracted-context) for context and file references.
