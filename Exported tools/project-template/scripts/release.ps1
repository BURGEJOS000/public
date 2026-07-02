# release.ps1
# Removes the in-progress label, posts a closing comment, and explicitly closes the issue.
#
# Usage:
#   scripts/release.ps1 -Issue 809 -Outcome "PR #823 merged"
#   scripts/release.ps1 -PR 823   -Outcome "escalated -- CI red, see comments"

param(
    [int]   $Issue,
    [int]   $PR,
    [Parameter(Mandatory)][string]$Outcome
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $Issue -and -not $PR) { Write-Error "Pass -Issue or -PR"; exit 1 }

$repo    = '{{REPO_SLUG}}'
$agent   = 'claude-interactive ({{GIT_USER}})'
$check   = [char]0x2705   # checkmark U+2705
$body    = "$check **$agent** finished -- $Outcome"
$tmp     = [System.IO.Path]::GetTempFileName()
[System.IO.File]::WriteAllText($tmp, $body, [System.Text.Encoding]::UTF8)

try {
    if ($Issue) {
        gh issue edit $Issue --repo $repo --remove-label 'in-progress'
        gh issue comment $Issue --repo $repo --body-file $tmp
        gh issue close $Issue --repo $repo --reason completed
        Write-Host "release: issue #$Issue closed"
    } else {
        gh pr edit $PR --repo $repo --remove-label 'in-progress'
        gh pr comment $PR --repo $repo --body-file $tmp
        Write-Host "release: PR #$PR label removed"
    }
} finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
}
