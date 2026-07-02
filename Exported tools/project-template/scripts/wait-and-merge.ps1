# wait-and-merge.ps1
# Polls CI status and squash-merges a PR once all checks pass.
# Delegates each check to merge-pr.ps1 (exit 0=merged, 1=failure, 2=pending).
#
# Exit codes:
#   0 = merged
#   1 = check failure or merge conflict (needs human)
#   2 = timed out while checks still pending (re-run to continue)
#
# Default window: 8 x 60s = 8 min, fits the 10-min PowerShell tool timeout.
# Pass -MaxAttempts if CI is known to run longer.
#
# Usage:
#   scripts/wait-and-merge.ps1 -PR 823 [-PollSeconds 60] [-MaxAttempts 8]

param(
    [Parameter(Mandatory)][int]$PR,
    [int]$PollSeconds  = 60,
    [int]$MaxAttempts  = 8
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 'merge-pr.ps1'
$attempt = 0

while ($attempt -lt $MaxAttempts) {
    $attempt++
    Write-Host "wait-and-merge: attempt $attempt/$MaxAttempts for PR #$PR"

    & $script -PR $PR
    $exit = $LASTEXITCODE

    if ($exit -eq 0) {
        Write-Host "wait-and-merge: PR #$PR merged successfully"
        exit 0
    }

    if ($exit -eq 1) {
        Write-Error "wait-and-merge: PR #$PR has a failure or conflict -- manual intervention needed"
        exit 1
    }

    # exit 2 = still pending
    Write-Host "wait-and-merge: checks still running, waiting $PollSeconds s..."
    Start-Sleep -Seconds $PollSeconds
}

Write-Host "wait-and-merge: TIMEOUT after $MaxAttempts attempts -- checks still pending; re-run to continue"
exit 2
