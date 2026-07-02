#!/usr/bin/env python3
"""
Scriptable GitHub issue listing for the github-issue-list skill.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path
from typing import Any
from urllib.parse import urlparse


@dataclass
class RepoContext:
    repo: str
    source: str


def run_command(args: list[str], cwd: Path | None = None) -> str:
    result = subprocess.run(
        args,
        cwd=str(cwd) if cwd else None,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    if result.returncode != 0:
        stderr = result.stderr.strip() or result.stdout.strip()
        raise RuntimeError(stderr or f"Command failed: {' '.join(args)}")
    return result.stdout.strip()


def parse_repo_from_remote(remote_url: str) -> str | None:
    remote_url = remote_url.strip()
    if not remote_url:
        return None

    if remote_url.startswith("git@github.com:"):
        path = remote_url.split(":", 1)[1]
    elif remote_url.startswith("ssh://git@github.com/"):
        path = urlparse(remote_url).path.lstrip("/")
    elif "github.com" in remote_url:
        path = urlparse(remote_url).path.lstrip("/")
    else:
        return None

    if path.endswith(".git"):
        path = path[:-4]

    parts = [part for part in path.split("/") if part]
    if len(parts) >= 2:
        return f"{parts[0]}/{parts[1]}"
    return None


def detect_repo(explicit_repo: str | None) -> RepoContext:
    if explicit_repo:
        return RepoContext(repo=explicit_repo, source="explicit")

    try:
        remote_url = run_command(["git", "remote", "get-url", "origin"])
    except RuntimeError:
        remotes = run_command(["git", "remote"]).splitlines()
        if not remotes:
            raise RuntimeError("Not a git repo with a configured remote. Pass --repo owner/repo.")
        remote_url = run_command(["git", "remote", "get-url", remotes[0].strip()])

    repo = parse_repo_from_remote(remote_url)
    if not repo:
        raise RuntimeError(
            "Could not resolve a GitHub repo from git remotes. Pass --repo owner/repo."
        )
    return RepoContext(repo=repo, source="git")


def ensure_gh_auth() -> None:
    run_command(["gh", "auth", "status"])


def build_gh_issue_list_command(args: argparse.Namespace, repo: str) -> list[str]:
    cmd = [
        "gh",
        "issue",
        "list",
        "--repo",
        repo,
        "--state",
        "open",
        "--limit",
        str(args.limit),
        "--json",
        "number,title,url,labels,assignees,author,createdAt,updatedAt,comments,milestone",
    ]
    for label in args.label:
        cmd.extend(["--label", label])
    if args.assignee:
        cmd.extend(["--assignee", args.assignee])
    if args.author:
        cmd.extend(["--author", args.author])
    if args.milestone:
        cmd.extend(["--milestone", args.milestone])
    if args.search:
        cmd.extend(["--search", args.search])
    return cmd


def fetch_issues(args: argparse.Namespace, repo: str) -> list[dict[str, Any]]:
    output = run_command(build_gh_issue_list_command(args, repo))
    try:
        return json.loads(output)
    except json.JSONDecodeError as exc:
        raise RuntimeError(f"Failed to parse gh output as JSON: {exc}") from exc


def sort_issues(issues: list[dict[str, Any]], sort_key: str) -> list[dict[str, Any]]:
    if sort_key == "updated":
        return sorted(issues, key=lambda item: item.get("updatedAt", ""), reverse=True)
    return sorted(issues, key=lambda item: item.get("number", 0))


def summarize(issues: list[dict[str, Any]]) -> dict[str, Any]:
    label_counts: Counter[str] = Counter()
    unassigned = 0

    for issue in issues:
        labels = issue.get("labels") or []
        if labels:
            for label in labels:
                name = label.get("name")
                if name:
                    label_counts[name] += 1
        assignees = issue.get("assignees") or []
        if not assignees:
            unassigned += 1

    return {
        "count": len(issues),
        "unassigned": unassigned,
        "top_labels": label_counts.most_common(5),
    }


def format_markdown(repo: str, issues: list[dict[str, Any]], sort_key: str) -> str:
    summary = summarize(issues)
    lines = [
        f"Repo: `{repo}`",
        f"Count: {summary['count']} open issues",
        f"Issues: https://github.com/{repo}/issues",
        f"Sort: {sort_key}",
        "",
    ]

    if not issues:
        lines.append("No open issues matched the requested filters.")
        return "\n".join(lines)

    lines.extend(
        [
            "| # | Title | Labels | Assignees | Updated |",
            "|---|-------|--------|-----------|---------|",
        ]
    )

    for issue in issues:
        labels = ", ".join(f"`{label['name']}`" for label in issue.get("labels") or []) or "-"
        assignees = ", ".join(
            f"@{assignee['login']}" for assignee in issue.get("assignees") or []
        ) or "-"
        updated = (issue.get("updatedAt") or "")[:10]
        title = issue.get("title", "").replace("|", "\\|")
        url = issue.get("url", "")
        number = issue.get("number", "")
        lines.append(
            f"| {number} | [#{number} {title}]({url}) | {labels} | {assignees} | {updated} |"
        )

    if summary["top_labels"]:
        top_labels = ", ".join(f"`{name}` ({count})" for name, count in summary["top_labels"])
        lines.extend(["", f"Top labels: {top_labels}"])
    if summary["unassigned"]:
        lines.append(f"Unassigned: {summary['unassigned']}")

    return "\n".join(lines)


def format_text(repo: str, issues: list[dict[str, Any]], sort_key: str) -> str:
    summary = summarize(issues)
    lines = [
        f"Repo: {repo}",
        f"Count: {summary['count']} open issues",
        f"Issues: https://github.com/{repo}/issues",
        f"Sort: {sort_key}",
    ]
    if not issues:
        lines.append("No open issues matched the requested filters.")
        return "\n".join(lines)

    for issue in issues:
        updated = (issue.get("updatedAt") or "")[:10]
        labels = ", ".join(label["name"] for label in issue.get("labels") or []) or "-"
        assignees = ", ".join(
            f"@{assignee['login']}" for assignee in issue.get("assignees") or []
        ) or "-"
        lines.append(
            f"#{issue.get('number')} {issue.get('title')} | labels: {labels} | assignees: {assignees} | updated: {updated}"
        )
    return "\n".join(lines)


def format_json(repo: str, issues: list[dict[str, Any]], sort_key: str) -> str:
    payload = {
        "repo": repo,
        "issues_url": f"https://github.com/{repo}/issues",
        "sort": sort_key,
        "summary": summarize(issues),
        "issues": issues,
    }
    return json.dumps(payload, indent=2)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="List open GitHub issues for a repo.")
    parser.add_argument("--repo", help="GitHub repo in owner/repo form")
    parser.add_argument("--label", action="append", default=[], help="Filter by label")
    parser.add_argument("--assignee", help="Filter by assignee")
    parser.add_argument("--author", help="Filter by author")
    parser.add_argument("--milestone", help="Filter by milestone")
    parser.add_argument("--search", help="GitHub issue search query")
    parser.add_argument(
        "--sort",
        choices=["number", "updated"],
        default="number",
        help="Sort by issue number or updated time",
    )
    parser.add_argument(
        "--format",
        choices=["markdown", "json", "text"],
        default="markdown",
        help="Output format",
    )
    parser.add_argument(
        "--limit",
        type=int,
        default=500,
        help="Maximum number of open issues to request from gh",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    try:
        repo_context = detect_repo(args.repo)
        ensure_gh_auth()
        issues = fetch_issues(args, repo_context.repo)
        issues = sort_issues(issues, args.sort)

        if args.format == "json":
            output = format_json(repo_context.repo, issues, args.sort)
        elif args.format == "text":
            output = format_text(repo_context.repo, issues, args.sort)
        else:
            output = format_markdown(repo_context.repo, issues, args.sort)

        sys.stdout.write(output)
        if output and not output.endswith("\n"):
            sys.stdout.write("\n")
        return 0
    except RuntimeError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
