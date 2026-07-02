# ticket-log.ps1
# Appends a timestamped log entry to a ticket scratchpad and optionally
# updates the Status, Last updated, and Next step fields.
#
# Usage:
#   scripts/ticket-log.ps1 -Issue 809 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809 `
#     -Entry "opened PR #823" [-NextStep "wait for CI"] [-Status "in-review"]

param(
    [Parameter(Mandatory)][int]   $Issue,
    [Parameter(Mandatory)][string]$Worktree,
    [Parameter(Mandatory)][string]$Entry,
    [string]$NextStep,
    [string]$Status
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$file = Join-Path $Worktree "docs/tickets/issue-$Issue.md"
if (-not (Test-Path $file)) {
    Write-Error "Scratchpad not found: $file"
    exit 1
}

$now    = Get-Date -Format 'yyyy-MM-dd HH:mm'
$agent  = 'claude-interactive ({{GIT_USER}})'
$dash   = [char]8212   # em dash U+2014, built at runtime to keep this file ASCII
$entry  = "- $now $agent $dash $Entry"

$lines  = [System.IO.File]::ReadAllLines($file, [System.Text.Encoding]::UTF8)
$out    = [System.Collections.Generic.List[string]]::new()
$skip   = $false

foreach ($line in $lines) {

    # Enter Next step section
    if ($NextStep -and $line -match '^## Next step') {
        $skip = $true
        $out.Add($line)
        $out.Add('')
        $out.Add($NextStep)
        continue
    }

    # Exit skip when next ## heading is reached
    if ($skip -and $line -match '^## ') { $skip = $false }

    if ($skip) { continue }

    # Update header fields
    if ($line -match '^- \*\*Last updated:\*\*') {
        $out.Add("- **Last updated:** $now by $agent")
        continue
    }
    if ($Status -and $line -match '^- \*\*Status:\*\*') {
        $out.Add("- **Status:** $Status")
        continue
    }

    $out.Add($line)

    # Insert log entry immediately after the ## Log heading
    if ($line -match '^## Log\s*$') {
        $out.Add($entry)
    }
}

[System.IO.File]::WriteAllLines($file, $out, [System.Text.Encoding]::UTF8)
Write-Host "ticket-log: updated $file"
