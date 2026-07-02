# check-branch-name.ps1
# Validates that a branch name follows the m<N>/<type>/<rest> convention
# and that the milestone prefix matches the issue's actual milestone.
# Called by open-pr.ps1 before creating a PR; can also be run standalone.
# Exits 0 on valid, 1 on mismatch (prints a clear error).
#
# Usage:
#   scripts/check-branch-name.ps1 -Branch m7/chore/issue-899 -Issue 899
#   scripts/check-branch-name.ps1 -Branch m7/chore/issue-899 -Milestone M7

param(
    [Parameter(Mandatory)][string]$Branch,
    [int]   $Issue,
    [string]$Milestone   # use when Issue isn't available; skips gh fetch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repo = '{{REPO_SLUG}}'

# 1. Structural check: must match m<digits>/<word>/<something>
if ($Branch -notmatch '^(m\d+)/([a-z]+)/(.+)$') {
    Write-Error "Branch '$Branch' does not match m<N>/<type>/<rest> (e.g. m7/chore/issue-899). Rename the branch before opening a PR."
    exit 1
}

$branchMPrefix = $Matches[1]   # e.g. "m7"

# 2. Resolve the expected milestone prefix
$expectedMPrefix = $null
if ($Milestone) {
    # Extract only the m<N> prefix — strip any trailing description (e.g. "M98 - Bug Reports" → "m98")
    $expectedMPrefix = ($Milestone.ToLower() -split '[\s\-–—]+')[0] -replace '^milestone', ''
    if ($expectedMPrefix -notmatch '^m\d') { $expectedMPrefix = "m$($expectedMPrefix -replace '^[^0-9]*','')" }
} elseif ($Issue) {
    $data = gh issue view $Issue --repo $repo --json milestone 2>$null | ConvertFrom-Json
    if (-not $data.milestone) {
        Write-Warning "Issue #$Issue has no milestone -- skipping milestone prefix check."
        Write-Host "check-branch-name: structural check passed ($Branch)"
        exit 0
    }
    $mTitle = $data.milestone.title
    # Extract only the m<N> prefix — strip any trailing description (e.g. "M98 - Bug Reports" → "m98")
    $expectedMPrefix = ($mTitle.ToLower() -split '[\s\-–—]+')[0] -replace '^milestone', ''
    if ($expectedMPrefix -notmatch '^m\d') { $expectedMPrefix = "m$($expectedMPrefix -replace '^[^0-9]*','')" }
} else {
    # No milestone info -- only structural check
    Write-Host "check-branch-name: structural check passed ($Branch) [no milestone to verify]"
    exit 0
}

# 3. Compare
if ($branchMPrefix -ne $expectedMPrefix) {
    Write-Error "Branch prefix '$branchMPrefix' does not match issue milestone '$expectedMPrefix' (expected branch prefix: $expectedMPrefix/...). Rename the branch or fix the milestone."
    exit 1
}

Write-Host "check-branch-name: OK -- $Branch matches $($expectedMPrefix.ToUpper())"
exit 0
