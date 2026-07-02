#!/usr/bin/env pwsh
# milestone-status.ps1 -- Project status dashboard.
# Reports milestone progress, issue/PR open-vs-closed totals, and the
# issues/PRs that need the maintainer's direct attention.
# ASCII-only by policy (PS 5.1 mangles non-ASCII no-BOM files); glyphs are
# built from char codes at runtime where a non-ASCII symbol is wanted.

[CmdletBinding()]
param(
    [string]$Repo = '{{REPO_SLUG}}',
    # Issues whose title contains this are human-only close gates.
    [string]$SignoffMatch = 'Milestone sign-off',
    # Labels that mark an item as needing a human (out of lane for loops).
    [string[]]$HumanLabels = @('blocked:human')
)

$ErrorActionPreference = 'Stop'

# --- runtime glyphs (kept out of the source bytes) -------------------------
$g = @{
    bar   = [char]0x2588  # full block
    light = [char]0x2591  # light shade
    ok    = [char]0x2713  # check
    warn  = [char]0x26A0  # warning
    arrow = [char]0x2192  # right arrow
}

function Invoke-Gh {
    param([string[]]$GhArgs)
    $out = & gh @GhArgs 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "gh $($GhArgs -join ' ') failed: $out"
    }
    return $out
}

function Get-SearchCount {
    param([string]$Query)
    $json = Invoke-Gh @('api', '-X', 'GET', 'search/issues',
        '-f', "q=$Query", '-f', 'per_page=1', '--jq', '.total_count')
    return [int]$json
}

function Write-Heading {
    param([string]$Text)
    Write-Host ''
    Write-Host $Text -ForegroundColor Cyan
    Write-Host ('-' * $Text.Length) -ForegroundColor DarkGray
}

# --- 1. Milestones ---------------------------------------------------------
Write-Heading 'MILESTONES'
$milestones = Invoke-Gh @('api', "repos/$Repo/milestones?state=all&per_page=100") |
    ConvertFrom-Json |
    Sort-Object title

$barWidth = 24
foreach ($m in $milestones) {
    $open = [int]$m.open_issues
    $closed = [int]$m.closed_issues
    $total = $open + $closed
    $pct = if ($total -gt 0) { [math]::Round(100 * $closed / $total) } else { 0 }
    $fill = if ($total -gt 0) { [int][math]::Round($barWidth * $closed / $total) } else { 0 }
    $bar = ($g.bar.ToString() * $fill) + ($g.light.ToString() * ($barWidth - $fill))
    $state = if ($m.state -eq 'closed') { " [$($g.ok) closed]" } else { '' }
    $label = '{0,-6}' -f $m.title
    $counts = '{0,3}/{1,-3} closed' -f $closed, $total
    Write-Host ("  {0} {1} {2,3}%  {3}{4}" -f $label, $bar, $pct, $counts, $state)
}

# --- 2. Issue & PR totals --------------------------------------------------
Write-Heading 'TOTALS'
$issuesOpen   = Get-SearchCount "repo:$Repo type:issue state:open"
$issuesClosed = Get-SearchCount "repo:$Repo type:issue state:closed"
$prsOpen      = Get-SearchCount "repo:$Repo type:pr state:open"
$prsClosed    = Get-SearchCount "repo:$Repo type:pr state:closed"

Write-Host ("  Issues   {0,4} open / {1,5} closed" -f $issuesOpen, $issuesClosed)
Write-Host ("  PRs      {0,4} open / {1,5} closed" -f $prsOpen, $prsClosed)

# --- 3. Needs your attention ----------------------------------------------
Write-Heading 'NEEDS YOUR ATTENTION'

# 3a. Stuck PRs: conflicting, changes-requested, or a failed check.
$prs = Invoke-Gh @('pr', 'list', '--repo', $Repo, '--state', 'open',
    '--limit', '200', '--json',
    'number,title,isDraft,mergeable,reviewDecision,statusCheckRollup,labels') |
    ConvertFrom-Json

$failConclusions = 'FAILURE', 'TIMED_OUT', 'CANCELLED', 'ERROR', 'ACTION_REQUIRED', 'STARTUP_FAILURE'
$stuckPrs = @()
foreach ($pr in $prs) {
    if ($pr.isDraft) { continue }
    $reasons = @()
    if ($pr.mergeable -eq 'CONFLICTING') { $reasons += 'merge conflict' }
    if ($pr.reviewDecision -eq 'CHANGES_REQUESTED') { $reasons += 'changes requested' }
    $failed = @($pr.statusCheckRollup | Where-Object {
        $failConclusions -contains $_.conclusion -or $_.state -eq 'FAILURE' -or $_.state -eq 'ERROR'
    })
    if ($failed.Count -gt 0) {
        $names = ($failed | ForEach-Object { $_.name } | Where-Object { $_ } | Select-Object -Unique)
        $reasons += "check failed: $($names -join ', ')"
    }
    if ($reasons.Count -gt 0) {
        $stuckPrs += [pscustomobject]@{ Number = $pr.number; Title = $pr.title; Reasons = $reasons }
    }
}

if ($stuckPrs.Count -gt 0) {
    Write-Host "  Stuck PRs (red / changes requested):" -ForegroundColor Yellow
    foreach ($pr in ($stuckPrs | Sort-Object Number)) {
        Write-Host ("    #{0} {1}" -f $pr.Number, $pr.Title)
        Write-Host ("        {0} {1}" -f $g.arrow, ($pr.Reasons -join '; ')) -ForegroundColor DarkYellow
    }
} else {
    Write-Host "  No stuck PRs. $($g.ok)" -ForegroundColor Green
}

# 3b. Human-only issues: sign-off gates + blocked:human labels.
$issues = Invoke-Gh @('issue', 'list', '--repo', $Repo, '--state', 'open',
    '--limit', '300', '--json', 'number,title,labels,milestone') |
    ConvertFrom-Json

$humanIssues = @()
foreach ($iss in $issues) {
    $names = @($iss.labels | ForEach-Object { $_.name })
    $why = @()
    if ($iss.title -match [regex]::Escape($SignoffMatch)) { $why += 'milestone sign-off (human-only close)' }
    foreach ($hl in $HumanLabels) { if ($names -contains $hl) { $why += $hl } }
    if ($why.Count -gt 0) {
        $ms = if ($iss.milestone) { $iss.milestone.title } else { '-' }
        $humanIssues += [pscustomobject]@{ Number = $iss.number; Title = $iss.title; Milestone = $ms; Why = ($why -join ', ') }
    }
}

Write-Host ''
if ($humanIssues.Count -gt 0) {
    Write-Host "  Human-only issues (sign-off / blocked:human):" -ForegroundColor Yellow
    foreach ($iss in ($humanIssues | Sort-Object Number)) {
        Write-Host ("    #{0} [{1}] {2}" -f $iss.Number, $iss.Milestone, $iss.Title)
        Write-Host ("        {0} {1}" -f $g.arrow, $iss.Why) -ForegroundColor DarkYellow
    }
} else {
    Write-Host "  No human-only issues outstanding. $($g.ok)" -ForegroundColor Green
}

Write-Host ''
Write-Host ("Summary: {0} stuck PR(s), {1} human-only issue(s) need you." -f $stuckPrs.Count, $humanIssues.Count) -ForegroundColor Cyan
