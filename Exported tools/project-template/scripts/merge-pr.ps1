# merge-pr.ps1
# Checks CI status for a PR and squash-merges if all checks are green.
# Exits 0 on successful merge, 2 if checks are still pending, 1 on failure.
#
# Usage:
#   scripts/merge-pr.ps1 -PR 823

param(
    [Parameter(Mandatory)][int]$PR
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$json = gh pr view $PR --repo {{REPO_SLUG}} `
    --json number,statusCheckRollup,mergeable,state 2>$null | ConvertFrom-Json

if ($json.state -ne 'OPEN') {
    Write-Error "PR #$PR is not open (state: $($json.state))"
    exit 1
}

if ($json.mergeable -eq 'CONFLICTING') {
    Write-Error "PR #$PR has merge conflicts"
    exit 1
}

$checks = $json.statusCheckRollup
if (-not $checks) {
    Write-Host "PR #${PR}: no checks reported yet (pending)"
    exit 2
}

$pending = $checks | Where-Object { $_.conclusion -notin @('SUCCESS','SKIPPED','NEUTRAL') }
$failed  = $checks | Where-Object { $_.conclusion -in  @('FAILURE','ERROR','CANCELLED','TIMED_OUT','ACTION_REQUIRED') }

if ($failed) {
    $names = ($failed | ForEach-Object { $_.name }) -join ', '
    Write-Error "PR #$PR has failing checks: $names"
    exit 1
}

if ($pending) {
    $names = ($pending | ForEach-Object { "$($_.name): $($_.status)" }) -join ', '
    Write-Host "PR #${PR}: checks still running: $names"
    exit 2
}

# All green
Write-Host "PR #${PR}: all checks green -- merging"
gh pr merge $PR --repo {{REPO_SLUG}} --squash
if ($LASTEXITCODE -ne 0) { Write-Error "gh pr merge failed"; exit 1 }

Write-Host "PR #${PR} merged."
exit 0
