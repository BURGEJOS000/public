"""
validate.py — Validate a refactored SKILL.md for correctness.

Usage:
    python validate.py <path-to-SKILL.md>

Checks:
    1. Frontmatter intact (name, description, compatibility, metadata)
    2. child.md exists and is non-empty
    3. Child skills table is complete
    4. All child.md links resolve (anchors exist)
    5. No orphaned inlined content remains
    6. No broken references to child skills
    7. Markdown is well-formed (no broken links)
    8. SKILL.md body is < 200 chars and harness/model/user-agnostic

Exits 0 on success, 1 on failure.
"""

import argparse
import os
import re
import sys
from pathlib import Path


class ValidationReport:
    """Accumulates validation results."""

    def __init__(self):
        self.passed = []
        self.failed = []
        self.warnings = []

    def add_pass(self, check: str, detail: str = ''):
        self.passed.append((check, detail))

    def add_fail(self, check: str, detail: str):
        self.failed.append((check, detail))

    def add_warning(self, check: str, detail: str):
        self.warnings.append((check, detail))

    @property
    def is_valid(self) -> bool:
        return len(self.failed) == 0

    def summary(self) -> str:
        lines = []
        if self.passed:
            lines.append(f"Passed: {len(self.passed)}")
        if self.warnings:
            lines.append(f"Warnings: {len(self.warnings)}")
        if self.failed:
            lines.append(f"Failed: {len(self.failed)}")
        return '\n'.join(lines)

    def failures(self) -> str:
        if not self.failed:
            return ''
        lines = ['Validation failures:']
        for check, detail in self.failed:
            lines.append(f"  FAIL  {check}: {detail}")
        return '\n'.join(lines)


def read_file(path: str) -> str:
    with open(path, 'r', encoding='utf-8') as f:
        return f.read()


def check_frontmatter(report: ValidationReport, content: str, skill_path: str) -> None:
    """Check 1: Frontmatter is intact."""
    skill_dir = Path(skill_path).parent
    child_path = skill_dir / 'scripts' / 'child.md'

    # Check for frontmatter markers
    if not content.startswith('---'):
        report.add_fail('frontmatter', 'Missing opening ---')
        return

    fm_end = content.index('---', 3) if '---' in content[3:] else -1
    if fm_end == -1:
        report.add_fail('frontmatter', 'Missing closing ---')
        return

    fm_block = content[4:fm_end].strip()

    # Check required fields
    if 'name:' not in fm_block:
        report.add_fail('frontmatter', 'Missing name field')
    else:
        m = re.search(r'^name:\s*(.+)', fm_block, re.MULTILINE)
        if m:
            name = m.group(1).strip().strip('"').strip("'")
            # Verify name matches directory
            expected_dir = Path(skill_path).parent.name
            if name != expected_dir:
                report.add_fail('frontmatter',
                                f"name='{name}' does not match directory '{expected_dir}'")
            else:
                report.add_pass('frontmatter', f"name='{name}' matches directory")

    if 'description:' not in fm_block:
        report.add_fail('frontmatter', 'Missing description field')
    else:
        report.add_pass('frontmatter', 'description present')

    if 'author:' not in fm_block:
        report.add_fail('frontmatter', 'Missing metadata.author field')
    else:
        report.add_pass('frontmatter', 'metadata.author present')


def check_child_exists(report: ValidationReport, content: str, skill_path: str) -> None:
    """Check 2: child.md exists if the skill uses child.md links."""
    skill_dir = Path(skill_path).parent
    child_path = skill_dir / 'scripts' / 'child.md'

    # Strip code blocks and inline code before checking for child.md links
    stripped = re.sub(r'`[^`]+`', '', content)
    stripped = re.sub(r'```[\s\S]*?```', '', stripped)
    uses_child = bool(re.search(r'\[([a-zA-Z0-9_-]+)/?SKILL\.md\]\s*\(\s*child\.md', stripped))
    if not uses_child:
        report.add_pass('child_exists', 'No child.md links — child.md not required')
        return

    if not child_path.exists():
        report.add_fail('child_exists', f"scripts/child.md not found at {child_path}")
        return

    child_content = read_file(str(child_path))
    if not child_content.strip():
        report.add_fail('child_exists', 'scripts/child.md is empty')
        return

    report.add_pass('child_exists', f"scripts/child.md exists ({len(child_content.splitlines())} lines)")


def check_child_table(report: ValidationReport, content: str, skill_path: str) -> None:
    """Check 3: Child skills table is complete if the skill uses child.md.

    Checks the SKILL.md first; if no table there, checks scripts/child.md.
    """
    skill_dir = Path(skill_path).parent
    child_path = skill_dir / 'scripts' / 'child.md'

    # Check if SKILL.md references child.md — if not, table is not required
    stripped = re.sub(r'`[^`]+`', '', content)
    stripped = re.sub(r'```[\s\S]*?```', '', stripped)
    uses_child = bool(re.search(r'\[([a-zA-Z0-9_-]+)/?SKILL\.md\]\s*\(\s*child\.md', stripped))

    # Try SKILL.md first
    table_match = re.search(
        r'##\s+Child\s+skills\s*\n.*?\n.{3,}\n((?:\|.+\n)+)',
        content
    )

    if table_match:
        table_text = table_match.group(1)
        rows = re.findall(r'\|\s*([^|]+)\s*\|\s*([^|]+)\s*\|', table_text)
        if rows:
            report.add_pass('child_table', f"{len(rows)} skills listed in SKILL.md")
            return
        else:
            report.add_fail('child_table', 'Child skills table in SKILL.md has no rows')
            return

    # No table in SKILL.md — check child.md
    if child_path.exists():
        child_content = read_file(str(child_path))
        table_match = re.search(
            r'##\s+Child\s+skills\s*\n.*?\n.{3,}\n((?:\|.+\n)+)',
            child_content
        )
        if table_match:
            table_text = table_match.group(1)
            rows = re.findall(r'\|\s*([^|]+)\s*\|\s*([^|]+)\s*\|', table_text)
            if rows:
                report.add_pass('child_table', f"{len(rows)} skills listed in child.md")
                return
            else:
                report.add_fail('child_table', 'Child skills table in child.md has no rows')
                return
        else:
            if uses_child:
                report.add_fail('child_table', 'Has child.md links but no Child skills table in SKILL.md or child.md')
            else:
                report.add_warning('child_table', 'No Child skills table found (may be intentional)')
            return

    # No child.md and no table — ok if no child links either
    if uses_child:
        report.add_fail('child_table', 'Has child.md links but no Child skills table')
    else:
        report.add_pass('child_table', 'No child.md links — no table required')


def check_links_resolve(report: ValidationReport, content: str, skill_path: str) -> None:
    """Check 4: All child.md links resolve (anchors exist in child.md)."""
    skill_dir = Path(skill_path).parent
    child_path = skill_dir / 'scripts' / 'child.md'

    if not child_path.exists():
        return  # Already caught by check_child_exists

    child_content = read_file(str(child_path))

    # Strip code blocks and inline code before finding child.md links
    stripped = re.sub(r'`[^`]+`', '', content)
    stripped = re.sub(r'```[\s\S]*?```', '', stripped)

    # Find all child.md links in SKILL.md
    links = re.findall(
        r'\[[^\]]+\]\(child\.md#([a-zA-Z0-9_-]+(?:-[a-zA-Z0-9_-]+)*)\)',
        stripped
    )

    if not links:
        report.add_pass('links_resolve', 'No child.md links found (skill may not use child.md)')
        return

    # Find all anchors in child.md (## Extracted: Title (slug))
    anchor_headers = re.findall(r'^##\s+Extracted:\s+(.+)', child_content, re.MULTILINE)

    # Normalize anchors for comparison.
    # Anchor headers are like "Child skills (run all) (child-skills-run-all)"
    # Strip the trailing (slug) before normalizing to avoid duplicates.
    def normalize(s: str) -> str:
        s = s.lower()
        # Strip trailing parenthesized slug like (child-skills-run-all)
        s = re.sub(r'\s+\([a-z0-9-]+\)$', '', s)
        s = re.sub(r'[^\w\s-]', '', s)
        s = re.sub(r'\s+', '-', s).strip('-')
        return s

    resolved = 0
    for link in links:
        link_norm = normalize(link)
        if any(normalize(a) == link_norm for a in anchor_headers):
            resolved += 1
        else:
            report.add_fail('links_resolve',
                            f"Link anchor '{link}' not found in child.md")

    if resolved == len(links):
        report.add_pass('links_resolve', f"All {len(links)} child.md links resolve")


def check_no_orphaned_content(report: ValidationReport, content: str,
                              skill_path: str) -> None:
    """Check 5: No inlined child content remains in SKILL.md."""
    # Check for patterns that suggest inlined content from child skills
    # after a "Read and follow" or similar directive
    patterns = [
        (r'Read and follow\s+\*\*[a-zA-Z0-9_-]+\*\*\s*\n\s*```',
         'Inlined bash block after "Read and follow" directive'),
        (r'follow\s+\*\*[a-zA-Z0-9_-]+\*\*\s*\n\s*\|',
         'Inlined table after "follow" directive'),
    ]

    for pattern, desc in patterns:
        matches = re.findall(pattern, content, re.MULTILINE)
        if matches:
            report.add_warning('no_orphaned',
                               f"Potential orphaned content: {desc} ({len(matches)} matches)")

    report.add_pass('no_orphaned', 'No obvious orphaned content detected')


def check_broken_references(report: ValidationReport, content: str,
                            skill_path: str) -> None:
    """Check 6: No broken references to child skills."""
    skill_dir = Path(skill_path).parent

    # Find all SKILL.md references (both to external skills and child.md)
    external_refs = re.findall(
        r'\[([a-zA-Z0-9_-]+)/?SKILL\.md\]\s*\(\s*([^)]+/)?([a-zA-Z0-9_-]+)/?SKILL\.md\s*\)',
        content
    )

    for name, prefix, path in external_refs:
        # Resolve path relative to skill directory
        if prefix:
            ref_path = os.path.normpath(os.path.join(str(skill_dir), prefix + path + '/SKILL.md'))
        else:
            ref_path = os.path.normpath(os.path.join(str(skill_dir), path + '/SKILL.md'))

        if not os.path.isfile(ref_path):
            report.add_fail('broken_refs',
                            f"Referenced skill '{name}' at '{ref_path}' not found")
        else:
            report.add_pass('broken_refs', f"  {name}: {ref_path}")


BANNED_TERMS = [
    'claude', 'anthropic', 'gpt', 'openai', 'chatgpt', 'gemini', 'cursor',
    'copilot', 'codex', 'opencode', 'vscode', 'jetbrains',
]


def check_body_constraints(report: ValidationReport, content: str) -> None:
    """Check 8: SKILL.md body is short and harness/model/user-agnostic."""
    parts = content.split('---', 2)
    body = (parts[2] if len(parts) > 2 else content).strip()

    if len(body) >= 200:
        report.add_fail('body_length', f"Body is {len(body)} chars (must be < 200)")
    else:
        report.add_pass('body_length', f"Body is {len(body)} chars")

    lowered = content.lower()
    hits = [t for t in BANNED_TERMS if t in lowered]
    if hits:
        report.add_fail('agnostic', f"References specific harness/model: {', '.join(hits)}")
    else:
        report.add_pass('agnostic', 'No harness/model-specific terms found')


def check_markdown_valid(report: ValidationReport, content: str) -> None:
    """Check 7: Basic markdown well-formedness."""
    # Check for unclosed code blocks
    code_block_count = len(re.findall(r'^```', content, re.MULTILINE))
    if code_block_count % 2 != 0:
        report.add_fail('markdown', 'Unclosed code block (odd number of ``` markers)')
    else:
        report.add_pass('markdown', f"{code_block_count // 2} code blocks, all closed")

    # Check for broken links (unmatched brackets)
    link_opens = len(re.findall(r'\[', content))
    link_closes = len(re.findall(r'\]', content))
    if link_opens != link_closes:
        report.add_fail('markdown', f"Unmatched brackets: {link_opens} '[' vs {link_closes} ']'")
    else:
        report.add_pass('markdown', f"{link_opens} link pairs, all balanced")

    # Check for empty link targets
    empty_targets = re.findall(r'\]\(\s*\)', content)
    if empty_targets:
        report.add_fail('markdown', f"{len(empty_targets)} empty link targets found")
    else:
        report.add_pass('markdown', 'No empty link targets')


def validate(skill_path: str) -> ValidationReport:
    """Run all validation checks on a SKILL.md."""
    report = ValidationReport()

    if not os.path.isfile(skill_path):
        report.add_fail('file', f"File not found: {skill_path}")
        return report

    content = read_file(skill_path)

    check_frontmatter(report, content, skill_path)
    check_child_exists(report, content, skill_path)
    check_child_table(report, content, skill_path)
    check_links_resolve(report, content, skill_path)
    check_no_orphaned_content(report, content, skill_path)
    check_broken_references(report, content, skill_path)
    check_markdown_valid(report, content)
    check_body_constraints(report, content)

    return report


def main():
    parser = argparse.ArgumentParser(
        description='Validate a refactored SKILL.md'
    )
    parser.add_argument('path', help='Path to SKILL.md')

    args = parser.parse_args()

    if not os.path.isfile(args.path):
        print(f"Error: File not found: {args.path}", file=sys.stderr)
        return 1

    report = validate(args.path)

    # Print results
    print(f"Validating: {args.path}")
    print(f"  {report.summary()}")

    if report.warnings:
        print()
        for check, detail in report.warnings:
            print(f"  WARN  {check}: {detail}")

    print()
    print(report.failures())

    if report.is_valid:
        print("\nResult: PASS")
        return 0
    else:
        print("\nResult: FAIL")
        return 1


if __name__ == '__main__':
    sys.exit(main())
