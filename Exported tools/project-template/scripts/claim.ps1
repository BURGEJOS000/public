# claim.ps1
# Adds the in-progress label and posts a claim comment on an issue or PR.
#
# Usage:
#   scripts/claim.ps1 -Issue 809
#   scripts/claim.ps1 -PR 823

param(
    [int]$Issue,
    [int]$PR
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $Issue -and -not $PR) { Write-Error "Pass -Issue or -PR"; exit 1 }

$repo   = '{{REPO_SLUG}}'
$agent  = 'claude-interactive ({{GIT_USER}})'
$robot  = [System.Char]::ConvertFromUtf32(0x1F916)
$body   = "$robot Picked up by **$agent** -- starting work."
$tmp    = [System.IO.Path]::GetTempFileName()
[System.IO.File]::WriteAllText($tmp, $body, [System.Text.Encoding]::UTF8)

try {
    if ($Issue) {
        gh issue edit $Issue --repo $repo --add-label 'in-progress'
        gh issue comment $Issue --repo $repo --body-file $tmp
        Write-Host "claim: issue #$Issue labelled in-progress"
    } else {
        gh pr edit $PR --repo $repo --add-label 'in-progress'
        gh pr comment $PR --repo $repo --body-file $tmp
        Write-Host "claim: PR #$PR labelled in-progress"
    }
} finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
}
