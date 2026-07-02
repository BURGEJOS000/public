# select-issues.ps1
# Lists eligible unclaimed open issues ranked by priority, ready for auto-implement.
# Filters out: in-progress issues, Paused-milestone issues, issues with an existing branch, issues with an open PR.
# Outputs a JSON array of selected issue objects to stdout.
#
# Usage:
#   scripts/select-issues.ps1 [-Max 5] [-BranchPrefixes "auto/issue-","feat/"]

param(
    [int]     $Max             = 5,
    [string[]]$BranchPrefixes  = @('auto/issue-', 'feat/', 'm\d+/')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo    = '{{REPO_SLUG}}'
$mainDir = '{{WORKTREE_ROOT}}/main'

# Fire all three independent data fetches in parallel
Write-Host "select-issues: fetching data..." -ForegroundColor Cyan

$jFetch   = Start-Job { git -C $using:mainDir fetch origin -q 2>$null }
$jIssues  = Start-Job { gh issue list --repo $using:repo --state open --json number,title,body,labels,milestone --limit 100 }
$jPRs     = Start-Job { gh pr list   --repo $using:repo --state open --json number,headRefName,body --limit 100 }
$jBranches= Start-Job { git -C $using:mainDir ls-remote --heads origin 2>$null }

$null = Wait-Job $jFetch, $jIssues, $jPRs, $jBranches

$issues         = (Receive-Job $jIssues  ) | ConvertFrom-Json
$openPRs        = (Receive-Job $jPRs     ) | ConvertFrom-Json
$remoteBranches = (Receive-Job $jBranches) -join "`n"
$null           =  Receive-Job $jFetch

Remove-Job $jFetch, $jIssues, $jPRs, $jBranches -Force

if (-not $remoteBranches) { $remoteBranches = '' }

function Test-IssueHasBranch([int]$n) {
    # Check local branches
    $local = git -C $mainDir branch --list "*issue-$n" "*issue-$n-*" 2>$null
    if ($local) { return $true }
    # Check remote
    if ($remoteBranches -match "issue-$n($|[^0-9])") { return $true }
    return $false
}

function Test-IssueHasOpenPR([int]$n) {
    foreach ($pr in $openPRs) {
        if ($pr.headRefName -match "issue-$n($|[^0-9])") { return $true }
        if ($pr.body -match "(?:Closes|Fixes|Resolves)\s+#$n\b") { return $true }
    }
    return $false
}

# 4. Filter
$eligible = foreach ($issue in $issues) {
    $labels = $issue.labels | ForEach-Object { $_.name }

    if ($labels -contains 'in-progress')  { continue }
    if ($labels -contains 'blocked:human') { continue }
    if ($labels -contains 'blocked:human-only') { continue }
    # The Paused milestone is "Do not implement" — skip regardless of labels.
    if ($issue.milestone -and $issue.milestone.title -eq 'Paused') { continue }
    if (Test-IssueHasBranch $issue.number)  { continue }
    if (Test-IssueHasOpenPR $issue.number)  { continue }

    # Priority rank: p1=1, p2=2, none=3
    $rank = 3
    if ($labels -contains 'priority:p1') { $rank = 1 }
    elseif ($labels -contains 'priority:p2') { $rank = 2 }

    [PSCustomObject]@{
        number   = $issue.number
        title    = $issue.title
        body     = $issue.body
        labels   = $labels
        priority = $rank
    }
}

# 5. Sort: priority asc, then issue number asc (oldest first)
$selected = @($eligible | Sort-Object priority, number | Select-Object -First $Max)

if ($selected.Count -eq 0) {
    Write-Host "select-issues: no eligible issues found." -ForegroundColor Yellow
    Write-Output '[]'
    exit 0
}

Write-Host "select-issues: selected $($selected.Count) issue(s): $($selected | ForEach-Object { '#'+$_.number } | Join-String -Separator ', ')" -ForegroundColor Green

$selected | ConvertTo-Json -Depth 5
