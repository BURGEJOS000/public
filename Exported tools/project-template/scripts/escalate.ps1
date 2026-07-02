# escalate.ps1
# Posts a Rule F escalation comment on a PR or issue.
# For PRs: resolves the head SHA and embeds it in the hidden marker.
# For issues: posts the issue-level variant (no SHA).
#
# Usage:
#   scripts/escalate.ps1 -PR 823    -Reason "CI red, can't fix without human"
#   scripts/escalate.ps1 -Issue 809 -Reason "touches CODEOWNERS-protected path"

param(
    [int]   $PR,
    [int]   $Issue,
    [Parameter(Mandatory)][string]$Reason
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $PR -and -not $Issue) { Write-Error "Pass -PR or -Issue"; exit 1 }

$repo  = '{{REPO_SLUG}}'
$stop  = [System.Char]::ConvertFromUtf32(0x1F6D1)   # U+1F6D1

$tmp = [System.IO.Path]::GetTempFileName()
try {
    if ($PR) {
        $headSha = gh pr view $PR --repo $repo --json headRefOid --jq '.headRefOid' 2>$null
        if (-not $headSha) { Write-Error "Could not resolve head SHA for PR #$PR"; exit 1 }
        $body = "<!-- escalated:$headSha --> $stop escalated to a human -- $Reason."
        [System.IO.File]::WriteAllText($tmp, $body, [System.Text.Encoding]::UTF8)
        gh pr comment $PR --repo $repo --body-file $tmp
        Write-Host "escalate: posted on PR #$PR (sha $($headSha.Substring(0,7)))"
    } else {
        $body = "<!-- escalated --> $stop escalated to a human -- $Reason."
        [System.IO.File]::WriteAllText($tmp, $body, [System.Text.Encoding]::UTF8)
        gh issue comment $Issue --repo $repo --body-file $tmp
        Write-Host "escalate: posted on issue #$Issue"
    }
} finally {
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
}
