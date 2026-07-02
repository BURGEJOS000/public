# new-worktree.ps1
# Fetches issue details, derives branch name and worktree path, and creates
# the worktree off origin/main. Prints branch=, worktree=, and issueJson= lines for callers.
# issueJson= is a temp file with all fields (including body) so downstream scripts
# (init-scratchpad, spec-interview) can skip their own gh fetches.
#
# Usage:
#   scripts/new-worktree.ps1 -Issue 809 [-Type feat]
#
# Outputs (stdout, one per line):
#   branch=m4/feat/issue-809
#   worktree={{WORKTREE_ROOT}}/m4-feat-issue-809
#   issueJson=C:/Users/.../AppData/Local/Temp/gh-issue-809.json

param(
    [Parameter(Mandatory)][int]$Issue,
    [string]$Type   # feat | fix | chore; inferred from labels if omitted
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo = '{{REPO_SLUG}}'

# Fetch issue (all fields including body so downstream scripts can skip their own fetch)
$json = gh issue view $Issue --repo $repo --json number,title,body,milestone,labels
$data = $json | ConvertFrom-Json
$issueJsonPath = Join-Path ([System.IO.Path]::GetTempPath()) "gh-issue-$Issue.json"
[System.IO.File]::WriteAllText($issueJsonPath, $json, [System.Text.Encoding]::UTF8)

if (-not $data.milestone) {
    Write-Error "Issue #$Issue has no milestone. Set one before starting work (agents.md Rule A)."
    exit 1
}

# Milestone prefix: "M4" -> "m4", "M98 - Bug Reports" -> "m98"
# Split on whitespace/dashes so trailing description is stripped, take first token only.
$mPrefix = ($data.milestone.title.ToLower() -split '[\s\-–—]+')[0] -replace '^milestone', ''
# Ensure it starts with m<digit>
if ($mPrefix -notmatch '^m\d') { $mPrefix = "m$($mPrefix -replace '^[^0-9]*','')" }

# Infer type from labels if not provided
if (-not $Type) {
    $labelNames = $data.labels | ForEach-Object { $_.name }
    if ($labelNames -match 'bug|type:bug') {
        $Type = 'fix'
    } elseif ($labelNames -match 'chore|docs|type:chore') {
        $Type = 'chore'
    } else {
        $Type = 'feat'
    }
}

$branch  = "$mPrefix/$Type/issue-$Issue"
$slug    = "$mPrefix-$Type-issue-$Issue"
$root    = '{{WORKTREE_ROOT}}'
$wt      = "$root/$slug"

if (Test-Path $wt) {
    Write-Host "new-worktree: $wt already exists, reusing"
} else {
    # Always fetch latest main before branching so the worktree starts current.
    Write-Host "new-worktree: fetching origin/main..."
    git fetch origin main --quiet
    if ($LASTEXITCODE -ne 0) { Write-Warning "fetch failed, worktree may be behind main" }
    git worktree add -B $branch $wt origin/main
    if ($LASTEXITCODE -ne 0) { Write-Error "git worktree add failed"; exit 1 }
    Write-Host "new-worktree: created $wt on $branch"
    Write-Host "new-worktree: installing dependencies..."
    Push-Location $wt
    pnpm install --frozen-lockfile --silent
    if ($LASTEXITCODE -ne 0) { Write-Warning "pnpm install failed - run manually" }
    Pop-Location
}

Write-Output "branch=$branch"
Write-Output "worktree=$wt"
Write-Output "issueJson=$issueJsonPath"
