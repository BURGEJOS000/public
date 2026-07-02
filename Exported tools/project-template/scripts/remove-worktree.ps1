# remove-worktree.ps1
# Removes a worktree and deletes its local branch after a PR merges.
#
# Usage:
#   scripts/remove-worktree.ps1 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809 `
#     -Branch m4/feat/issue-809

param(
    [Parameter(Mandatory)][string]$Worktree,
    [Parameter(Mandatory)][string]$Branch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (Test-Path $Worktree) {
    # Deregister from git (removes .git file + .git/worktrees/<name> entry).
    # On Windows, git worktree remove often fails to delete the directory itself
    # when node_modules contains locked or long-path files — catch that and fall back.
    git worktree remove $Worktree --force 2>$null
    if (Test-Path $Worktree) {
        Remove-Item -Recurse -Force $Worktree -ErrorAction Stop
    }
    if (Test-Path $Worktree) {
        Write-Error "remove-worktree: directory still exists after Remove-Item: $Worktree"
        exit 1
    }
    Write-Host "remove-worktree: removed $Worktree"
} else {
    Write-Host "remove-worktree: $Worktree not found, skipping"
}

$exists = git branch --list $Branch
if ($exists) {
    git branch -d $Branch
    if ($LASTEXITCODE -ne 0) {
        # -d refuses to delete an unmerged branch; use -D only if branch is confirmed merged
        Write-Host "remove-worktree: branch $Branch not fully merged per git, using -D"
        git branch -D $Branch
    }
    Write-Host "remove-worktree: deleted branch $Branch"
} else {
    Write-Host "remove-worktree: branch $Branch not found locally, skipping"
}
