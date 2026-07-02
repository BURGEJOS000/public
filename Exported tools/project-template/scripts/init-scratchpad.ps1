# init-scratchpad.ps1
# Copies the scratchpad template and fills the header for a given issue.
# Skips silently if the scratchpad already exists (resume case).
# Exits 0 always; prints "exists" or "created" to stdout.
#
# -IssueJson: path to cached JSON from new-worktree.ps1 (all fields incl. body).
#   When provided, skips gh fetch and appends ## Raw issue body so spec-interview
#   can derive the spec without its own gh fetch.
#
# Usage:
#   scripts/init-scratchpad.ps1 -Issue 809 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809 `
#     -Branch m4/feat/issue-809 [-IssueJson C:/Temp/gh-issue-809.json]

param(
    [Parameter(Mandatory)][int]   $Issue,
    [Parameter(Mandatory)][string]$Worktree,
    [Parameter(Mandatory)][string]$Branch,
    [string]$IssueJson   # optional: path to cached JSON; fetches fresh if omitted
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$dest = Join-Path $Worktree "docs/tickets/issue-$Issue.md"

if (Test-Path $dest) {
    Write-Output "exists"
    exit 0
}

$src = Join-Path $Worktree "docs/tickets/_template.md"
if (-not (Test-Path $src)) { Write-Error "Template not found: $src"; exit 1 }

# Load issue data -- use cached JSON when available to avoid a redundant gh fetch
$repo = '{{REPO_SLUG}}'
if ($IssueJson -and (Test-Path $IssueJson)) {
    $data = [System.IO.File]::ReadAllText($IssueJson, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
} else {
    $data = gh issue view $Issue --repo $repo --json number,title,body,milestone,labels | ConvertFrom-Json
}

$title     = $data.title
$milestone = if ($data.milestone) { $data.milestone.title } else { '?' }
$now       = Get-Date -Format 'yyyy-MM-dd HH:mm'
$agent     = 'claude-interactive ({{GIT_USER}})'
$slug      = Split-Path $Worktree -Leaf
$wtPath    = $Worktree -replace '\\', '/'
$url       = "https://github.com/$repo/issues/$Issue"

$content = [System.IO.File]::ReadAllText($src, [System.Text.Encoding]::UTF8)

# Replace template placeholders in the header block
$content = $content -replace '# Issue #<n> [^`r`n]*', "# Issue #$Issue -- $title"
$content = $content -replace 'https://github\.com/[^/]+/[^/]+/issues/<n>', $url
$content = $content -replace '- \*\*Milestone:\*\* <M\?>',       "- **Milestone:** $milestone"
$content = $content -replace '- \*\*Branch / worktree:\*\*.*',   "- **Branch / worktree:** ``$Branch`` / ``$wtPath``"
$content = $content -replace '- \*\*PR:\*\*.*',                  "- **PR:** -- until opened"
$content = $content -replace '- \*\*Status:\*\* not-started.*',  "- **Status:** in-progress"
$content = $content -replace '- \*\*Last updated:\*\* <[^>]+>',  "- **Last updated:** $now by $agent"

# Append raw issue body so spec-interview can derive the spec without a gh fetch
$issueBody = if ($data.body) { $data.body } else { '' }
$content += "`n`n## Raw issue body`n`n<!-- Populated by init-scratchpad.ps1. spec-interview reads this to skip a gh fetch. -->`n`n$issueBody`n"

[System.IO.File]::WriteAllText($dest, $content, [System.Text.Encoding]::UTF8)
Write-Host "init-scratchpad: created $dest"
Write-Output "created"
