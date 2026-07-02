# open-pr.ps1
# Runs the test gate, pushes the branch, and creates a PR with full linkage.
# Exits 0 and prints the PR URL on success, 1 on any failure.
#
# Usage:
#   scripts/open-pr.ps1 -Issue 809 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809 `
#     -Title "feat: ..." -Milestone "M4" [-Body "extra body text"] [-Labels "label1","label2"]

param(
    [Parameter(Mandatory)][int]   $Issue,
    [Parameter(Mandatory)][string]$Worktree,
    [Parameter(Mandatory)][string]$Title,
    [Parameter(Mandatory)][string]$Milestone,
    [string]  $Body   = '',
    [string[]]$Labels = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# 1. Branch name check (before running the expensive gate)
$branch = git -C $Worktree rev-parse --abbrev-ref HEAD
Write-Host "==> Checking branch name..."
& "$PSScriptRoot\check-branch-name.ps1" -Branch $branch -Issue $Issue
if ($LASTEXITCODE -ne 0) { exit 1 }

# 2. Gate
Write-Host "==> Running test gate..."
& "$PSScriptRoot\run-gate.ps1" -Worktree $Worktree
if ($LASTEXITCODE -ne 0) { Write-Error "Gate failed. Fix errors before opening PR."; exit 1 }

# 3. Push
Write-Host "==> Pushing $branch..."
git -C $Worktree push --set-upstream origin $branch
if ($LASTEXITCODE -ne 0) { Write-Error "Push failed"; exit 1 }

# 4. Build PR body in a temp file (avoids PS5.1 quote-mangling with --body)
$closes  = "Closes #$Issue"
$prBody  = if ($Body) { "$Body`n`n$closes" } else { $closes }
$tmpBody = [System.IO.Path]::GetTempFileName()
[System.IO.File]::WriteAllText($tmpBody, $prBody, [System.Text.Encoding]::UTF8)

# 5. Create PR
$labelArgs = @()
foreach ($l in $Labels) { $labelArgs += '--label'; $labelArgs += $l }

try {
    gh pr create `
        --repo {{REPO_SLUG}} `
        --head $branch `
        --base main `
        --title $Title `
        --body-file $tmpBody `
        --milestone $Milestone `
        @labelArgs
    if ($LASTEXITCODE -ne 0) { Write-Error "gh pr create failed"; exit 1 }
}
finally {
    Remove-Item $tmpBody -Force -ErrorAction SilentlyContinue
}

# 6. Print URL
$url = gh pr view $branch --repo {{REPO_SLUG}} --json url --jq '.url' 2>$null
Write-Host "==> PR opened: $url"
exit 0
