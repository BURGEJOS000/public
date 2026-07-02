# start-ticket.ps1
# Runs new-worktree.ps1 and claim.ps1 in parallel (Phase 1), then
# init-scratchpad, ticket-log, and commit-scratchpad sequentially (Phase 2).
# Single entry-point for the /start-ticket command.
#
# Exits 0 on success or resume; 1 on error.
#
# Usage:
#   scripts/start-ticket.ps1 -Issue 809 [-Type feat]

param(
    [Parameter(Mandatory)][int]$Issue,
    [string]$Type   # feat | fix | chore; inferred from labels if omitted
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = $PSScriptRoot

# Phase 1 — parallel: create worktree + claim issue (no dependency between them)
Write-Host "==> Phase 1: creating worktree and claiming issue..." -ForegroundColor Cyan

$jWT = Start-Job {
    $ErrorActionPreference = 'Stop'
    if ($using:Type) {
        & "$($using:scriptDir)\new-worktree.ps1" -Issue $using:Issue -Type $using:Type
    } else {
        & "$($using:scriptDir)\new-worktree.ps1" -Issue $using:Issue
    }
}

$jClaim = Start-Job {
    $ErrorActionPreference = 'Stop'
    & "$($using:scriptDir)\claim.ps1" -Issue $using:Issue
}

$null = Wait-Job $jWT, $jClaim

# Surface any failures before proceeding
if ($jWT.State -ne 'Completed') {
    $null = Receive-Job $jWT -ErrorAction SilentlyContinue
    Remove-Job $jWT, $jClaim -Force
    Write-Error "new-worktree.ps1 failed -- ensure issue #$Issue has a milestone and labels set."
    exit 1
}

# Parse structured output lines from new-worktree.ps1
$wtLines  = @(Receive-Job $jWT)
$null     = Receive-Job $jClaim  # output not needed; failures are non-fatal (label may already exist)
Remove-Job $jWT, $jClaim -Force

$branch   = ($wtLines | Where-Object { $_ -match '^branch='   }) -replace '^branch=',   ''
$worktree = ($wtLines | Where-Object { $_ -match '^worktree=' }) -replace '^worktree=', ''
$issueJson= ($wtLines | Where-Object { $_ -match '^issueJson='}) -replace '^issueJson=', ''

if (-not $branch -or -not $worktree) {
    Write-Error "new-worktree.ps1 did not output branch= / worktree= lines. Raw output:`n$($wtLines -join "`n")"
    exit 1
}

$branch   = $branch.Trim()
$worktree = $worktree.Trim()
$issueJson= $issueJson.Trim()

Write-Host "  branch   = $branch"
Write-Host "  worktree = $worktree"

# Phase 2 — sequential: init scratchpad (depends on worktree existing)
Write-Host "==> Phase 2: initializing scratchpad..." -ForegroundColor Cyan

$spArgs = @('-Issue', $Issue, '-Worktree', $worktree, '-Branch', $branch)
if ($issueJson) { $spArgs += @('-IssueJson', $issueJson) }
$spResult = & "$scriptDir\init-scratchpad.ps1" @spArgs

if ($spResult -eq 'exists') {
    Write-Host "start-ticket: scratchpad already exists -- resuming issue #$Issue"
    Write-Host ""
    & "$scriptDir\resume-ticket.ps1" -Issue $Issue
    exit 0
}

& "$scriptDir\ticket-log.ps1" `
    -Issue    $Issue `
    -Worktree $worktree `
    -Entry    "claimed issue, created worktree, initialized scratchpad" `
    -NextStep "run /spec-interview $Issue to fill AC and verification plan" `
    -Status   "in-progress"

& "$scriptDir\commit-scratchpad.ps1" -Issue $Issue -Worktree $worktree -Message "initialize scratchpad for #$Issue"

Write-Host ""
Write-Host "Ticket #$Issue started" -ForegroundColor Green
Write-Host "Branch  : $branch"
Write-Host "Worktree: $worktree"
Write-Host "Next    : /spec-interview $Issue"
Write-Host ""
