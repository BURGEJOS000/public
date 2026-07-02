# Refactor Skill — Workflow

Extract inlined child-skill content from a SKILL.md into **child.md** files
under the skill's `scripts/` directory, then replace the inlined blocks with
relative links. This reduces runtime context because the agent only reads the
child file when the workflow step actually invokes that child.
## Skill refactor discipline

- Keep always-on context lean—load child skill content only when a workflow step invokes it.
- **Invest in the tools layer**—deterministic scripts beat longer prompts.
- Prefer on-demand `child.md` links over inlining large blocks in `SKILL.md`.
- Audit skills periodically; remove stale facts and re-validate after model upgrades.

## Scope

| In scope | Out of scope (unless user asks) |
|----------|----------------------------------|
| Analyze a skill's SKILL.md for inlined child-skill references | Creating new skills from scratch |
| Extract referenced content into `child.md` files | Renaming skills or changing frontmatter |
| Replace inlined blocks with relative `[name/SKILL.md](child.md#section)` links | Modifying skills outside `skills/` |
| Validate the refactored skill with `scripts/validate.py` | Committing changes unless explicitly asked |
| Handle both `Child skills` tables and inline path references | Refactoring skills that already use child.md |

## Safety (non-negotiable)

- **Never** modify SKILL.md frontmatter (name, description, compatibility, metadata).
- **Never** change the skill's public workflow — only move content to child.md and update references.
- **Always** run `scripts/validate.py` after refactoring; stop if validation fails.
- **Never** commit or push unless the user explicitly asks after validation passes.
- **Preserve** all bash code blocks, tables, and markdown formatting from child content.
- **Never** delete content — only move it. If extraction is ambiguous, leave the original and add a TODO comment.
- **Enforce the slim SKILL.md pattern** — after refactoring, ensure the target skill's SKILL.md contains only frontmatter, context references to scripts/workflow.md, and rules. All workflow steps, scope, safety, and conventions must be in `workflow.md`.
- **Keep SKILL.md harness-, model-, and user-agnostic** — never name a specific CLI, IDE, AI model, or individual user in SKILL.md or workflow.md; write instructions that work for any agent harness.
- **Never allow the SKILL.md body to reach or exceed 200 characters** — everything below the frontmatter (title plus context reference) must total less than 200 characters. This applies even when there are no child-skill references to extract; if the skill's own Scope/Safety/Workflow/etc. content is what's pushing the body over, move it into `workflow.md` (creating it if needed) and leave only a pointer line.

## Child.md conventions

Each child.md file lives at `skills/<group>/<skill-name>/scripts/child.md` and contains:

- A `## Child skills` section listing referenced skills with relative paths
- Extracted sections keyed by the section header they replaced, e.g. `## Extracted: <section-title>`
- Each extracted section preserves the original markdown exactly
- A `## References` section at the bottom listing the canonical paths of referenced skills

### Child.md structure

```markdown
# Child skills extracted from <skill-name>

## Child skills

| Skill | Path |
|-------|------|
| <name> | [SKILL.md](<relative-path-to-SKILL.md>) |

## Extracted: <section-title>

<Exact original content from the SKILL.md section>

## References

- <skill-name>: <relative path to child skill's SKILL.md or child.md>
```

## Forked context

When refactoring more than one skill in a request, or when the target skill's
SKILL.md is large, run steps 2–5 for each target skill in a **forked context**
(e.g. the `Agent` tool with an isolated worktree) rather than inline in the
main conversation. The subagent reads the target SKILL.md, runs the scripts,
and reports back only the summary from step 6 — the full file contents never
land in the orchestrating context. Refactor each skill in its own fork so
failures or large diffs in one skill don't bleed into another's context.

Do this inline (no fork) only for a single small skill where forking would
cost more than it saves.

## Workflow

### 1. Identify the target skill

Ask the user for the skill to refactor. Resolve the path:

```bash
# Canonical path (preferred)
skills/<group>/<skill-name>/SKILL.md

# Fallback: top-level
skills/<skill-name>/SKILL.md
```

If the user provides a skill name (e.g. `wf-run`, `cr-all`), search for it under `skills/`.

### 2. Analyze the skill

Run the analysis script to find all child-skill references and inlined content:

```bash
python scripts/extract_children.py analyze <path-to-SKILL.md>
```

This script outputs a JSON report with:

| Field | Description |
|-------|-------------|
| `skill_name` | Name from frontmatter |
| `skill_path` | Absolute path to SKILL.md |
| `total_lines` | Total lines in the file |
| `child_references` | List of `{name, path, line, section}` objects found in markdown links and inline text |
| `inlined_sections` | List of `{title, start_line, end_line, referenced_by}` objects where content from a child skill is inlined |
| `estimated_reduction` | Estimated line reduction after extraction |

The script uses these heuristics to identify inlined child content:

1. **Markdown links to SKILL.md** — patterns like `[name/SKILL.md](../group/name/SKILL.md)` or `[name/SKILL.md](../../group/name/SKILL.md)`
2. **Inline references** — text like "follow **git-commit** § Workflow steps 2–3" or "read and follow **scratch**"
3. **Section headers matching child skill names** — e.g. "Read and follow **git-commit**" followed by bash blocks or workflow steps
4. **Child skills tables** — tables with columns for skill name and SKILL.md path

### 3. Extract child content

Run the extraction script to create child.md files:

```bash
python scripts/extract_children.py extract <path-to-SKILL.md>
```

This script:

1. Creates `scripts/` directory if it does not exist
2. For each inlined section identified in step 2:
   - Copies the original content verbatim into `scripts/child.md`
   - Prepends the extracted section with `## Extracted: <section-title>`
   - Updates the `## Child skills` table with all referenced skills
3. Returns the list of created/updated files

The script is deterministic: running it twice produces the same output.

### 4. Replace inlined blocks with links

Run the consolidation script to update the SKILL.md:

```bash
python scripts/consolidate.py <path-to-SKILL.md>
```

This script:

1. Reads the SKILL.md and child.md files
2. For each extracted section, replaces the inlined content with a relative link:
   ```markdown
   Read and follow [git-commit/SKILL.md](child.md#extracted-git-commit) for commit rules.
   ```
3. Preserves all other content (frontmatter, skill's own workflow, tables, code blocks)
4. Writes the updated SKILL.md only if changes were made
5. Prints a summary of changes: sections extracted, links added, line reduction

### 4a. Enforce the 200-char body cap

Even if step 2 found no child references (or step 3 had nothing to extract),
the body may still exceed 200 chars because of the skill's own inlined
Scope/Safety/Workflow content. Always check and fix this before validating:

```bash
python scripts/extract_children.py slim <path-to-SKILL.md>
```

This script:

1. Computes body length the same way `validate.py` does (everything after the closing frontmatter `---`).
2. If the body is already under 200 chars, does nothing.
3. Otherwise, keeps the title and any existing pointer lines (e.g. "Read and follow [workflow.md](workflow.md#...)"), moves everything else verbatim into `workflow.md` (creating it if it doesn't exist, appending if it does), and replaces the moved content in SKILL.md with a single pointer line to the new `workflow.md` anchor.
4. Exits 1 with a warning if the body is still >= 200 chars afterward (e.g. the title itself is too long) — this needs manual review.

### 5. Validate the refactored skill

Run the validation script to ensure the refactored skill is correct:

```bash
python scripts/validate.py <path-to-SKILL.md>
```

This script checks:

| Check | Description |
|-------|-------------|
| Frontmatter intact | name, description, compatibility, metadata unchanged |
| child.md exists | `scripts/child.md` is present and non-empty |
| Child skills table complete | All referenced skills appear in the table |
| Links resolve | All `[name/SKILL.md](child.md#...)` anchors exist in child.md |
| No orphaned content | No inlined child content remains in SKILL.md |
| No broken references | All child skill paths resolve to existing files |
| Markdown valid | No malformed links or broken section anchors |

If any check fails, the script exits with code 1 and prints the failures.

### 6. Report results

Return to the user:

- Skill name and path
- Original line count and new line count
- Number of child sections extracted
- Number of links added
- Validation result (pass/fail)
- List of child.md sections created

Example output:

```
Refactored: skills/wf/wf-run/SKILL.md
  Original: 472 lines → New: 210 lines (55% reduction)
  Extracted: 8 sections → scripts/child.md
  Links added: 8
  Validation: PASS

Child sections:
  - Extracted: scratch (phase 0)
  - Extracted: wf-status (phase 0a)
  - Extracted: git-worktree-create (phase 4)
  - Extracted: wf-push (phase 6)
  - Extracted: wf-close (phase 7)
```

## Edge cases

| Situation | Action |
|-----------|--------|
| Skill has no child references | Report "no child references found" and skip child extraction, but still run `extract_children.py slim` to enforce the 200-char body cap |
| Body exceeds 200 chars after slimming (e.g. title alone is too long) | Report the failure; do not guess — ask the user how to shorten the title |
| child.md already exists | Skip extraction; report existing child.md and offer to update |
| Inlined content is ambiguous (references multiple children) | Leave inlined; add TODO comment in child.md noting the ambiguity |
| Child skill path is external (not in skills/) | Do not extract; keep the original inline reference |
| Script fails with an error | Report the error; do not modify SKILL.md |

## What to return

- Summary of changes (before/after line counts, sections extracted)
- Validation result
- Path to the refactored SKILL.md and child.md
- Suggested next step: re-run install scripts if changes are committed

## Examples

```text
/refactor-skill wf-run
/refactor-skill cr-all
/refactor-skill skills/wf/wf-run/SKILL.md
```

## Related skills

- **scratch** — referenced by many wf-* skills; often a good extraction target
- **git-commit** — frequently inlined in git and wf skills
- **git-push** — commonly composed in wf-push and wf-run
- **git-pr-complete** — referenced in wf-close
