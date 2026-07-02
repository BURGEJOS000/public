"""
consolidate.py — Replace inlined child-skill content in SKILL.md with
relative links to child.md sections.

Usage:
    python consolidate.py <path-to-SKILL.md>

Reads the SKILL.md and scripts/child.md, identifies inlined sections that
have been extracted, and replaces them with markdown links like:

    [git-commit/SKILL.md](child.md#extracted-git-commit)

The script is deterministic: running it twice produces the same output
(the second run finds no changes and exits cleanly).
"""

import argparse
import os
import re
import sys
from pathlib import Path


def read_file(path: str) -> str:
    """Read a file and return its content."""
    with open(path, 'r', encoding='utf-8') as f:
        return f.read()


def write_file(path: str, content: str) -> None:
    """Write content to a file."""
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)


def find_frontmatter_end(lines: list) -> int:
    """Find the line index where frontmatter ends (after the closing ---)."""
    in_fm = False
    for i, line in enumerate(lines):
        if line.strip() == '---':
            if in_fm:
                return i
            in_fm = True
    return 0


def extract_child_sections(child_path: str) -> dict:
    """Parse child.md and return {anchor: (start_line, end_line, content)}.

    Each extracted section is keyed by its anchor name.
    """
    child_content = read_file(child_path)
    child_lines = child_content.split('\n')

    sections = {}
    current_anchor = None
    current_start = None
    current_lines = []

    for i, line in enumerate(child_lines):
        m = re.match(r'^##\s+Extracted:\s+(.+)', line)
        if m:
            # Save previous section if any
            if current_anchor is not None and current_start is not None:
                sections[current_anchor] = {
                    'title': current_anchor,
                    'start': current_start,
                    'content': '\n'.join(current_lines)
                }
            # Start new section
            current_anchor = m.group(1).strip()
            current_start = i
            current_lines = []
        elif current_anchor is not None:
            if line.startswith('## '):
                # End of current section (next section header)
                sections[current_anchor] = {
                    'title': current_anchor,
                    'start': current_start,
                    'content': '\n'.join(current_lines)
                }
                current_anchor = None
                current_start = None
                current_lines = []
            else:
                current_lines.append(line)

    # Close the last section
    if current_anchor is not None and current_start is not None:
        sections[current_anchor] = {
            'title': current_anchor,
            'start': current_start,
            'content': '\n'.join(current_lines)
        }

    return sections


def find_extractable_sections(
    skill_lines: list,
    skill_start: int,
    child_sections: dict
) -> list:
    """Find sections in SKILL.md that match child.md extracted sections.

    Matches by section title: a SKILL.md section "## Foo" matches a child.md
    section "## Extracted: Foo (...)".  Also matches sections that contain
    inline child-skill references with substantive content.

    Returns list of {section_start, section_end, anchor, title, child_content}.
    """
    extractable = []
    skill_end = len(skill_lines)

    # Find all ## section boundaries
    section_boundaries = []
    for i, line in enumerate(skill_lines):
        m = re.match(r'^##\s+(.+)', line)
        if m:
            section_boundaries.append((i, m.group(1).strip()))

    # Build a lookup: section title -> child section data
    # child.md anchors are like "Child skills (run all) (child-skills-run-all)"
    # or "Workflow run - <DISPLAY_ID> (workflow-run-display_id)"
    # Strip the trailing (slug) part to get the title.
    title_to_child = {}
    for anchor, data in child_sections.items():
        # Match the last parenthesized word-group slug like (workflow-run-display_id)
        m = re.match(r'^(.+?)\s+\([a-z0-9_\-]+\)$', anchor)
        if m:
            title = m.group(1).strip()
        else:
            title = anchor.strip()
        title_to_child[title] = {'anchor': anchor, 'data': data}

    # Strategy 1: Direct title match between SKILL.md sections and child.md
    for idx, (start, title) in enumerate(section_boundaries):
        end = section_boundaries[idx + 1][0] if idx + 1 < len(section_boundaries) else skill_end

        if title in title_to_child:
            child_info = title_to_child[title]
            child_data = child_info['data']
            section_text = '\n'.join(skill_lines[start:end])
            # Check for unclosed code blocks — if the section opens a code
            # block that closes in a later section, skip it (cross-section
            # code blocks cannot be safely extracted).
            block_count = len(re.findall(r'^```', section_text, re.MULTILINE))
            if block_count % 2 != 0:
                continue
            content_lines = [l for l in skill_lines[start:end]
                             if l.strip() and not l.strip().startswith('#')]
            if len(content_lines) > 3:
                extractable.append({
                    'section_start': start,
                    'section_end': end,
                    'title': title,
                    'anchor': child_info['anchor'],
                    'child_content': child_data['content'],
                    'ref_name': title,
                    'content_lines': len(content_lines)
                })

    # Strategy 2: Sections with inline child-skill references
    inline_refs = []
    for i, line in enumerate(skill_lines):
        m = re.search(r'(?:read|follow)\s+(?:and\s+)?\*\*([a-zA-Z0-9_-]+)\*\*', line, re.IGNORECASE)
        if m:
            skill_name = m.group(1)
            lookahead = ''.join(skill_lines[i:min(i + 20, skill_end)])
            if re.search(r'```|^\|', lookahead, re.MULTILINE):
                inline_refs.append((i, skill_name))

    for i, line in enumerate(skill_lines):
        m = re.search(r'Inherit\s+all\s+rules\s+from\s+(.+?)\.', line, re.IGNORECASE)
        if m:
            for ref in re.findall(r'\*\*([a-zA-Z0-9_-]+)\*\*', m.group(1)):
                inline_refs.append((i, ref))

    for idx, (start, title) in enumerate(section_boundaries):
        end = section_boundaries[idx + 1][0] if idx + 1 < len(section_boundaries) else skill_end

        # Skip if already matched by title
        if title in title_to_child:
            continue

        section_refs = [name for pos, name in inline_refs
                        if pos >= start and pos < end]

        if section_refs:
            content_lines = [l for l in skill_lines[start:end]
                             if l.strip() and not l.strip().startswith('#')]
            if len(content_lines) > 3:
                for name in section_refs:
                    # Find a child section that references this skill name
                    for anchor, child_data in child_sections.items():
                        if name in anchor or name in title:
                            extractable.append({
                                'section_start': start,
                                'section_end': end,
                                'title': title,
                                'anchor': anchor,
                                'child_content': child_data['content'],
                                'ref_name': name,
                                'content_lines': len(content_lines)
                            })
                            break

    # Deduplicate: keep the largest matching section per title
    by_title = {}
    for entry in extractable:
        key = entry['title']
        if key not in by_title or entry['content_lines'] > by_title[key]['content_lines']:
            by_title[key] = entry

    return list(by_title.values())


def build_link_text(entry: dict, full_child_content: str) -> str:
    """Build the replacement link text for an extractable entry.

    Uses the child skill names from the Child skills table in child.md
    as the link text. Falls back to ref_name.
    """
    # Try to extract skill names from the Child skills table in full child.md
    skill_names = []
    for m in re.finditer(r'\|\s*([a-zA-Z0-9_-]+)\s*\|\s*\[SKILL\.md\]', full_child_content):
        skill_names.append(m.group(1))
    # Also match inline SKILL.md links in the section content
    if not skill_names:
        child_content = entry.get('child_content', '')
        for m in re.finditer(r'\[([a-zA-Z0-9_-]+)/?SKILL\.md\]', child_content):
            skill_names.append(m.group(1))

    if skill_names:
        # Use the first skill name as the link text
        display = skill_names[0]
    else:
        display = entry.get('ref_name', 'child')

    # Build anchor: normalize the anchor from child.md
    anchor_slug = _normalize_anchor(entry['anchor'])
    return f"[{display}/SKILL.md](child.md#{anchor_slug})"


def _normalize_anchor(anchor: str) -> str:
    """Normalize a child.md anchor to a URL-safe slug."""
    # Strip "Extracted: " prefix if present
    slug = anchor.replace('Extracted: ', '')
    # Strip trailing (slug) if present
    m = re.match(r'^(.+?)\s+\([a-z0-9-]+\)$', slug)
    if m:
        slug = m.group(1)
    slug = slug.lower()
    slug = re.sub(r'[^\w\s-]', '', slug)
    slug = re.sub(r'\s+', '-', slug).strip('-')
    return slug


def consolidate(skill_path: str) -> int:
    """Run the consolidation: replace inlined content with child.md links."""
    skill_dir = Path(skill_path).parent
    child_path = skill_dir / 'scripts' / 'child.md'

    if not child_path.exists():
        print(f"Error: child.md not found at {child_path}", file=sys.stderr)
        return 1

    skill_content = read_file(skill_path)
    skill_lines = skill_content.split('\n')

    # Find frontmatter boundary
    fm_end = find_frontmatter_end(skill_lines)

    # Parse child.md sections
    child_sections = extract_child_sections(str(child_path))

    if not child_sections:
        print("No extracted sections found in child.md")
        return 0

   # Read full child.md content for link text extraction
    full_child_content = read_file(str(child_path))

    # Find extractable sections in SKILL.md
    extractable = find_extractable_sections(skill_lines, fm_end, child_sections)

    if not extractable:
        print("No inlined sections found to consolidate.")
        print("The SKILL.md may already be clean, or child.md has no matching sections.")
        return 0

    # Build replacement map: section_start -> (replacement_text, skip_to_line)
    replacements = []
    for entry in extractable:
        link = build_link_text(entry, full_child_content)
        replacements.append({
            'start': entry['section_start'],
            'end': entry['section_end'],
            'link': link,
            'title': entry['title'],
            'ref_name': entry['ref_name']
        })

    # Sort by start line descending (so we can replace from bottom to top)
    replacements.sort(key=lambda r: r['start'], reverse=True)

    # Apply replacements
    new_lines = list(skill_lines)
    for repl in replacements:
        # Replace the entire section with a brief reference
        # Keep the section header, replace the body
        header_line = new_lines[repl['start']]
        replacement = f"{header_line.rstrip()}\n\n{repl['link']} — see scripts/child.md for full content.\n"
        new_lines[repl['start']:repl['end']] = [replacement]

    new_content = '\n'.join(new_lines)

    # Count changes
    old_lines = len(skill_lines)
    new_lines_count = len(new_lines)
    reduction = old_lines - new_lines_count

    # Write the updated file
    write_file(skill_path, new_content)

    # Print summary
    print(f"Consolidated: {skill_path}")
    print(f"  Sections replaced: {len(replacements)}")
    for repl in sorted(replacements, key=lambda r: r['start']):
        print(f"    - {repl['title']} -> {repl['link']}")
    print(f"  Original: {old_lines} lines -> New: {new_lines_count} lines ({reduction} lines removed)")

    return 0


def main():
    parser = argparse.ArgumentParser(
        description='Replace inlined child-skill content with child.md links'
    )
    parser.add_argument('path', help='Path to SKILL.md')

    args = parser.parse_args()

    if not os.path.isfile(args.path):
        print(f"Error: File not found: {args.path}", file=sys.stderr)
        return 1

    return consolidate(args.path)


if __name__ == '__main__':
    sys.exit(main())
