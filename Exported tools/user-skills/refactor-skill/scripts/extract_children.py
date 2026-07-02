"""
extract_children.py — Analyze and extract child-skill content from a SKILL.md.

Usage:
    python extract_children.py analyze <path-to-SKILL.md>
    python extract_children.py extract <path-to-SKILL.md>
    python extract_children.py slim <path-to-SKILL.md>
    python extract_children.py --help

The analyze command outputs a JSON report identifying child-skill references
and inlined content. The extract command creates scripts/child.md with
extracted sections. The slim command enforces the hard 200-char body cap by
moving any content beyond the title and pointer lines into workflow.md, even
when no child-skill references exist.

All commands are deterministic: running them twice produces the same output.
"""

import argparse
import json
import os
import re
import sys
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import List, Optional, Tuple


@dataclass
class ChildReference:
    name: str
    path: str
    line: int
    section: str


@dataclass
class InlinedSection:
    title: str
    start_line: int
    end_line: int
    referenced_by: List[str]


@dataclass
class AnalysisReport:
    skill_name: str
    skill_path: str
    total_lines: int
    child_references: List[ChildReference]
    inlined_sections: List[InlinedSection]
    estimated_reduction: int


# Patterns for identifying child skill references in markdown
# Matches: [name/SKILL.md](../group/name/SKILL.md) or [name/SKILL.md](../../group/name/SKILL.md)
SKILL_MD_LINK_RE = re.compile(
    r'\[([a-zA-Z0-9_-]+)/?SKILL\.md\]\s*\(\s*([^)]+/)?([a-zA-Z0-9_-]+)/?SKILL\.md\s*\)'
)

# Matches: **skill-name** followed by section reference or skill invocation
BOLD_SKILL_RE = re.compile(r'\*\*([a-zA-Z0-9_-]+)\*\*')

# Matches: skills/<group>/<name>/SKILL.md paths in text
SKILLS_PATH_RE = re.compile(
    r'skills/([a-zA-Z0-9_-]+)/([a-zA-Z0-9_-]+)/SKILL\.md'
)

# Matches: Child skills table
CHILD_TABLE_RE = re.compile(
    r'##\s+Child\s+skills\s*\n.*?\n.{3,}.*?\n(.+?)(?=\n##|\Z)',
    re.DOTALL
)

# Matches: "Read and follow **name**" or "follow **name**" or "read **name**"
FOLLOW_RE = re.compile(
    r'(?:read|follow)\s+(?:and\s+)?\*\*([a-zA-Z0-9_-]+)\*\*',
    re.IGNORECASE
)

# Matches: "§ Workflow steps" or "§ N" section references
SECTION_REF_RE = re.compile(
    r'§\s*(\d+(?:\.\d+)*)\s*(.*)',
    re.IGNORECASE
)

# Matches: "Inherit all rules from **a**, **b**, and **c**"
INHERIT_RE = re.compile(
    r'Inherit\s+all\s+rules\s+from\s+(.+?)\.',
    re.IGNORECASE
)


def read_lines(path: str) -> List[str]:
    """Read a file and return lines with trailing newlines stripped."""
    with open(path, 'r', encoding='utf-8') as f:
        return f.readlines()


def extract_frontmatter_name(lines: List[str]) -> str:
    """Extract the 'name' field from YAML frontmatter."""
    in_frontmatter = False
    for line in lines:
        if line.strip() == '---':
            in_frontmatter = not in_frontmatter
            continue
        if in_frontmatter:
            m = re.match(r'^name:\s*(.+)', line)
            if m:
                return m.group(1).strip().strip('"').strip("'")
    return ''


def find_child_references(lines: List[str], skill_path: str) -> List[ChildReference]:
    """Find all child-skill references in the SKILL.md content."""
    references = []
    skill_dir = str(Path(skill_path).parent)

    for i, line in enumerate(lines, start=1):
        # Find SKILL.md links: [name/SKILL.md](../group/name/SKILL.md)
        for m in SKILL_MD_LINK_RE.finditer(line):
            name = m.group(1)
            # Combine group(2) (e.g. '../') + group(3) (e.g. 'cr') to get
            # the full relative path like '../cr'
            prefix = m.group(2) or ''
            suffix = m.group(3) or ''
            rel_path = prefix + suffix
            # Resolve relative to the skill's directory
            abs_path = os.path.normpath(os.path.join(skill_dir, rel_path))
            references.append(ChildReference(
                name=name,
                path=abs_path,
                line=i,
                section=''
            ))

        # Find skills/<group>/<name>/SKILL.md paths in text
        for m in SKILLS_PATH_RE.finditer(line):
            group = m.group(1)
            name = m.group(2)
            references.append(ChildReference(
                name=name,
                path=f'skills/{group}/{name}/SKILL.md',
                line=i,
                section=''
            ))

        # Find bold skill names in "follow **name**" or "read **name**" contexts
        for m in FOLLOW_RE.finditer(line):
            name = m.group(1)
            # Skip if it's a section header or common word
            if name.lower() in ('summary', 'plan', 'log', 'scope', 'safety',
                                'workflow', 'edge', 'failure', 'harness'):
                continue
            # Check if this skill name exists in the skills directory
            if _skill_exists(name):
                references.append(ChildReference(
                    name=name,
                    path='',
                    line=i,
                    section=''
                ))

        # Find "Inherit all rules from **a**, **b**, and **c**"
        for m in INHERIT_RE.finditer(line):
            sources = m.group(1)
            for skill_name in re.findall(r'\*\*([a-zA-Z0-9_-]+)\*\*', sources):
                if _skill_exists(skill_name):
                    references.append(ChildReference(
                        name=skill_name,
                        path='',
                        line=i,
                        section=''
                    ))

    return references


def _skill_exists(name: str) -> bool:
    """Check if a skill name exists in the skills directory."""
    # scripts/ → refactor-skill/ → util/ → skills/ (parent of skills is repo root)
    script_path = Path(__file__).resolve()
    # Go up: scripts → refactor-skill → util → skills → repo root
    repo_root = script_path.parent.parent.parent.parent.parent
    skills_dir = repo_root / 'skills'

    # Check grouped: skills/<group>/<name>/SKILL.md
    for group_dir in skills_dir.iterdir():
        if not group_dir.is_dir():
            continue
        skill_file = group_dir / name / 'SKILL.md'
        if skill_file.exists():
            return True

    # Check top-level: skills/<name>/SKILL.md
    if (skills_dir / name / 'SKILL.md').exists():
        return True

    return False


def find_inlined_sections(
    lines: List[str],
    references: List[ChildReference],
    skill_path: str
) -> List[InlinedSection]:
    """Find sections in the SKILL.md that contain inlined child-skill content."""
    inlined = []
    skill_dir = str(Path(skill_path).parent)
    skill_name = extract_frontmatter_name(lines)

    # Build a lookup: for each reference, find the section it belongs to
    ref_by_name = {}
    for ref in references:
        if ref.name not in ref_by_name:
            ref_by_name[ref.name] = []
        ref_by_name[ref.name].append(ref)

    # Find section boundaries
    sections = _find_sections(lines)

    for section in sections:
        section_text = ''.join(lines[section.start:section.end])
        section_refs = []

        for ref_name, ref_list in ref_by_name.items():
            # Check if this section contains content from the referenced skill
            # Heuristic: section contains bash blocks, workflow steps, or tables
            # that match the referenced skill's typical content
            for ref in ref_list:
                if ref.line >= section.start + 1 and ref.line < section.end + 1:
                    # The reference line is within this section
                    # Check if the section has substantive content (not just a link)
                    content_lines = [l for l in lines[section.start:section.end]
                                     if l.strip() and not l.strip().startswith('#')]
                    if len(content_lines) > 3:
                        section_refs.append(ref_name)

        if section_refs:
            inlined.append(InlinedSection(
                title=section.title,
                start_line=section.start + 1,  # 1-indexed
                end_line=section.end,
                referenced_by=list(set(section_refs))
            ))

    return inlined


@dataclass
class Section:
    title: str
    start: int
    end: int


def _find_sections(lines: List[str]) -> List[Section]:
    """Find all ## section boundaries in the file.

    end is exclusive (points to the next ## header or len(lines)).
    """
    sections = []
    current_title = None
    current_start = 0

    for i, line in enumerate(lines):
        m = re.match(r'^##\s+(.+)', line)
        if m:
            if current_title is not None:
                sections.append(Section(
                    title=current_title.strip(),
                    start=current_start,
                    end=i  # exclusive — next header line
                ))
            current_title = m.group(1)
            current_start = i

    # Close the last section (to end of file)
    if current_title is not None:
        sections.append(Section(
            title=current_title.strip(),
            start=current_start,
            end=len(lines)  # exclusive
        ))

    return sections


def compute_analysis_report(skill_path: str) -> AnalysisReport:
    """Compute a full analysis report for a SKILL.md file."""
    lines = read_lines(skill_path)
    skill_name = extract_frontmatter_name(lines)
    references = find_child_references(lines, skill_path)
    inlined = find_inlined_sections(lines, references, skill_path)

    # Calculate estimated reduction
    inlined_lines = sum(s.end_line - s.start_line for s in inlined)
    # Each extracted section saves ~2 lines of link text
    estimated_reduction = max(0, inlined_lines - len(inlined) * 2)

    return AnalysisReport(
        skill_name=skill_name,
        skill_path=os.path.abspath(skill_path),
        total_lines=len(lines),
        child_references=[asdict(r) for r in references],
        inlined_sections=[asdict(s) for s in inlined],
        estimated_reduction=estimated_reduction
    )


def cmd_analyze(args: argparse.Namespace) -> int:
    """Run the analyze command."""
    skill_path = args.path
    if not os.path.isfile(skill_path):
        print(f"Error: File not found: {skill_path}", file=sys.stderr)
        return 1

    report = compute_analysis_report(skill_path)
    print(json.dumps(asdict(report), indent=2))
    return 0


def cmd_extract(args: argparse.Namespace) -> int:
    """Run the extract command to create scripts/child.md."""
    skill_path = args.path
    if not os.path.isfile(skill_path):
        print(f"Error: File not found: {skill_path}", file=sys.stderr)
        return 1

    lines = read_lines(skill_path)
    skill_name = extract_frontmatter_name(lines)
    skill_dir = Path(skill_path).parent
    scripts_dir = skill_dir / 'scripts'

    # Create scripts/ directory
    scripts_dir.mkdir(exist_ok=True)

    references = find_child_references(lines, skill_path)
    inlined = find_inlined_sections(lines, references, skill_path)

    if not inlined:
        print(f"No inlined child sections found in {skill_path}")
        return 0

    # Build child.md content
    child_lines = [f'# Child skills extracted from {skill_name}\n\n']

    # Child skills table
    child_lines.append('## Child skills\n\n')
    child_lines.append('| Skill | Path |\n')
    child_lines.append('|-------|------|\n')

    seen_skills = set()
    for section in inlined:
        for ref_name in section.referenced_by:
            if ref_name not in seen_skills:
                seen_skills.add(ref_name)
                child_lines.append(f'| {ref_name} | [SKILL.md](../{ref_name}/SKILL.md) |\n')

    child_lines.append('\n')

    # Extracted sections
    for section in inlined:
        anchor = _slug_to_anchor(section.title)
        child_lines.append(f'## Extracted: {section.title} ({anchor})\n\n')
        # Skip the first line (the ## header) since we already have the Extracted: header
        content = lines[section.start_line - 1:section.end_line]
        # Skip the leading ## header line
        if content and re.match(r'^##\s+', content[0]):
            content = content[1:]
        # Close any unclosed code blocks at the end of the extracted content
        content_text = ''.join(content)
        block_count = len(re.findall(r'^```', content_text, re.MULTILINE))
        if block_count % 2 != 0:
            content.append('```\n')
        child_lines.extend(content)
        child_lines.append('\n')

    # References section — unique skills only
    child_lines.append('## References\n\n')
    seen_refs = set()
    for ref in references:
        key = ref.name
        if key in seen_refs:
            continue
        seen_refs.add(key)
        if ref.path:
            child_lines.append(f'- **{ref.name}**: `{ref.path}`\n')
        else:
            child_lines.append(f'- **{ref.name}** (inline reference at line {ref.line})\n')

    # Write child.md
    child_path = scripts_dir / 'child.md'
    with open(child_path, 'w', encoding='utf-8') as f:
        f.writelines(child_lines)

    print(f"Extracted {len(inlined)} sections to {child_path}")
    for section in inlined:
        print(f"  - {section.title} (lines {section.start_line}-{section.end_line})")

    return 0


def _slug_to_anchor(title: str) -> str:
    """Convert a section title to a markdown anchor slug."""
    slug = title.lower()
    slug = re.sub(r'[^\w\s-]', '', slug)
    slug = re.sub(r'\s+', '-', slug)
    slug = slug.strip('-')
    return slug


def _split_frontmatter(content: str) -> Tuple[str, str]:
    """Split content into (frontmatter_block_with_dashes, body)."""
    parts = content.split('---', 2)
    if len(parts) > 2:
        return f"---{parts[1]}---", parts[2].lstrip('\n')
    return '', content


POINTER_LINE_RE = re.compile(
    r'^(?:Read and follow|See)\s+\[[^\]]+\]\(\s*(?:workflow|child)\.md[^)]*\).*$',
    re.MULTILINE
)


def cmd_slim(args: argparse.Namespace) -> int:
    """Ensure the SKILL.md body is under 200 chars by moving extra content
    into workflow.md, regardless of whether it references other skills.

    The body is everything after the closing frontmatter '---'. Anything
    beyond the title and existing pointer lines (e.g. "Read and follow
    [workflow.md](workflow.md#...)") is moved verbatim into workflow.md.
    """
    skill_path = args.path
    if not os.path.isfile(skill_path):
        print(f"Error: File not found: {skill_path}", file=sys.stderr)
        return 1

    content = Path(skill_path).read_text(encoding='utf-8')
    frontmatter, body = _split_frontmatter(content)
    body = body.rstrip('\n')

    if len(body) < 200:
        print(f"Body is {len(body)} chars (< 200). Nothing to slim.")
        return 0

    body_lines = body.split('\n')

    title_idx = next((i for i, l in enumerate(body_lines) if re.match(r'^#\s+.+', l)), None)
    title_line = body_lines[title_idx] if title_idx is not None else ''
    rest = body_lines[title_idx + 1:] if title_idx is not None else body_lines

    kept = []
    extra_lines = []
    for line in rest:
        if line.strip() == '' and not extra_lines:
            continue
        if POINTER_LINE_RE.match(line.strip()):
            kept.append(line)
        else:
            extra_lines.append(line)

    extra_text = '\n'.join(extra_lines).strip()
    if not extra_text:
        print("Body exceeds 200 chars but no extractable content found "
              "(only frontmatter/title/pointer lines). Manual review needed.")
        return 1

    skill_dir = Path(skill_path).parent
    workflow_path = skill_dir / 'workflow.md'
    skill_name = extract_frontmatter_name(content.split('\n'))

    first_heading_m = re.search(r'^##?\s+(.+)', extra_text, re.MULTILINE)
    anchor_title = first_heading_m.group(1).strip() if first_heading_m else 'workflow'
    anchor = _slug_to_anchor(anchor_title)

    if workflow_path.exists():
        existing = workflow_path.read_text(encoding='utf-8').rstrip('\n')
        workflow_path.write_text(existing + '\n\n' + extra_text + '\n', encoding='utf-8')
    else:
        heading = f"# {skill_name or skill_dir.name} — Workflow\n\n" if skill_name or skill_dir.name else ''
        workflow_path.write_text(heading + extra_text + '\n', encoding='utf-8')

    pointer = f"Read and follow [workflow.md](workflow.md#{anchor}) for scope, safety, and workflow."
    if not any(pointer == k.strip() for k in kept):
        kept.append(pointer)

    new_body_lines = [title_line, ''] + [l for l in kept if l.strip()]
    new_body = '\n'.join(new_body_lines).strip() + '\n'
    new_content = frontmatter + '\n\n' + new_body

    Path(skill_path).write_text(new_content, encoding='utf-8')

    final_body = _split_frontmatter(new_content)[1].rstrip('\n')
    print(f"Slimmed: {skill_path}")
    print(f"  Body: {len(body)} chars -> {len(final_body)} chars")
    print(f"  Moved content to {workflow_path}")
    if len(final_body) >= 200:
        print("  WARNING: body is still >= 200 chars; manual review needed.", file=sys.stderr)
        return 1
    return 0


def main():
    parser = argparse.ArgumentParser(
        description='Analyze and extract child-skill content from a SKILL.md'
    )
    subparsers = parser.add_subparsers(dest='command', help='Command to run')

    # analyze subcommand
    analyze_parser = subparsers.add_parser('analyze', help='Analyze child references')
    analyze_parser.add_argument('path', help='Path to SKILL.md')

    # extract subcommand
    extract_parser = subparsers.add_parser('extract', help='Extract child content to child.md')
    extract_parser.add_argument('path', help='Path to SKILL.md')

    # slim subcommand
    slim_parser = subparsers.add_parser(
        'slim', help='Force SKILL.md body under 200 chars by moving extra content to workflow.md'
    )
    slim_parser.add_argument('path', help='Path to SKILL.md')

    args = parser.parse_args()

    if args.command is None:
        parser.print_help()
        return 1

    if args.command == 'analyze':
        return cmd_analyze(args)
    elif args.command == 'extract':
        return cmd_extract(args)
    elif args.command == 'slim':
        return cmd_slim(args)
    else:
        parser.print_help()
        return 1


if __name__ == '__main__':
    sys.exit(main())
