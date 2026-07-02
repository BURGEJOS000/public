# resume-ticket.ps1
# Locates the worktree for an issue, reads the scratchpad Next step, and prints
# a handoff summary so a resumed session knows exactly where to continue.
# If the worktree is gone but the branch was pushed, prints the recovery command.
#
# Usage:
#   scripts/resume-ticket.ps1 -Issue 809

param(
    [Parameter(Mandatory)][int]$Issue
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo    = '{{REPO_SLUG}}'
$wtRoot  = '{{WORKTREE_ROOT}}'
$mainDir = "$wtRoot/main"

# 1. Find worktree directory (any slug containing "issue-<n>")
$wt = Get-ChildItem -Path $wtRoot -Directory -ErrorAction SilentlyContinue |
      Where-Object { $_.Name -match "issue-$Issue($|[^0-9])" } |
      Select-Object -First 1

if ($wt) {
    $wtPath = $wt.FullName -replace '\\', '/'
    Write-Host ""
    Write-Host "=== Resume: issue #$Issue ===" -ForegroundColor Cyan

    # Branch
    $branch = git -C $wtPath rev-parse --abbrev-ref HEAD 2>$null
    Write-Host "Worktree : $wtPath"
    Write-Host "Branch   : $branch"

    # Scratchpad
    $scratch = Join-Path $wt.FullName "docs/tickets/issue-$Issue.md"
    if (Test-Path $scratch) {
        $lines   = [System.IO.File]::ReadAllLines($scratch, [System.Text.Encoding]::UTF8)
        # Status field
        $statusLine = $lines | Where-Object { $_ -match '^\- \*\*Status:\*\*' } | Select-Object -First 1
        if ($statusLine) { Write-Host "Status   : $($statusLine -replace '^\- \*\*Status:\*\*\s*', '')" }

        # Next step section
        $inNext = $false
        $nextLines = [System.Collections.Generic.List[string]]::new()
        foreach ($line in $lines) {
            if ($line -match '^## Next step') { $inNext = $true; continue }
            if ($inNext -and $line -match '^## ')  { break }
            if ($inNext -and $line.Trim()) { $nextLines.Add($line) }
        }
        if ($nextLines.Count -gt 0) {
            Write-Host ""
            Write-Host "Next step:" -ForegroundColor Yellow
            $nextLines | ForEach-Object { Write-Host "  $_" }
        } else {
            Write-Host "Next step: (not set)"
        }
    } else {
        Write-Host "Scratchpad: not found at $scratch"
    }

    Write-Host ""
    exit 0
}

# 2. Worktree gone -- look for a pushed branch
Write-Host "resume-ticket: no local worktree for issue #$Issue -- checking remote..." -ForegroundColor Yellow
git -C $mainDir fetch origin -q 2>$null

$remote = git -C $mainDir ls-remote --heads origin 2>$null |
          Select-String "issue-$Issue($|[^0-9])"

if ($remote) {
    # Parse branch name from refs/heads/...
    $refLine = ($remote | Select-Object -First 1).Line
    $branch  = ($refLine -replace '^[0-9a-f]+\s+refs/heads/', '').Trim()
    $slug    = $branch -replace '/', '-'
    $wtPath  = "$wtRoot/$slug"

    Write-Host ""
    Write-Host "=== Recover: issue #$Issue ===" -ForegroundColor Yellow
    Write-Host "Branch pushed: $branch"
    Write-Host "Run to restore worktree:"
    Write-Host "  git -C $mainDir worktree add -B $branch $wtPath origin/$branch"
    Write-Host ""
    Write-Host "Then read the scratchpad and follow Next step."
    Write-Host ""
    exit 0
}

# 3. Nothing found
Write-Error "No worktree or pushed branch found for issue #$Issue. Has work started?"
exit 1
