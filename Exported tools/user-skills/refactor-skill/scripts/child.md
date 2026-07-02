## Child skills

| Skill | Path |
|-------|------|
| workflow | ../workflow.md |
| extract_children | ./extract_children.py |
| consolidate | ./consolidate.py |
| validate | ./validate.py |

## Extracted: Context

Load before acting:

- **`workflow.md`** — full workflow, safety rules, 6-step process, edge cases, and forked-context guidance for refactoring multiple/large skills.
- **`scripts/extract_children.py`** — analyze/extract child-skill content (`analyze` → JSON report; `extract` → child.md).
- **`scripts/consolidate.py`** — replace inlined blocks with relative links, write updated SKILL.md.
- **`scripts/validate.py`** — validate links, frontmatter, and no orphaned content.

**Never put workflow steps or rules here — they live in `workflow.md`.**
