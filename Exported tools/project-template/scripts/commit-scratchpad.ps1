# commit-scratchpad.ps1
# Stages and commits the ticket scratchpad in a worktree.
#
# Usage:
#   scripts/commit-scratchpad.ps1 -Issue 809 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809 `
#     [-Message "initialize scratchpad"]

param(
    [Parameter(Mandatory)][int]   $Issue,
    [Parameter(Mandatory)][string]$Worktree,
    [string]$Message = "update scratchpad for #$Issue"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$file = "docs/tickets/issue-$Issue.md"
$path = Join-Path $Worktree $file

if (-not (Test-Path $path)) { Write-Error "Scratchpad not found: $path"; exit 1 }

git -C $Worktree add $file
if ($LASTEXITCODE -ne 0) { Write-Error "git add failed"; exit 1 }

# Check if there's actually anything staged
$staged = git -C $Worktree diff --cached --name-only
if (-not $staged) {
    Write-Host "commit-scratchpad: no changes to commit"
    exit 0
}

git -C $Worktree commit -m "chore: $Message"
if ($LASTEXITCODE -ne 0) { Write-Error "git commit failed"; exit 1 }

Write-Host "commit-scratchpad: committed $file"
