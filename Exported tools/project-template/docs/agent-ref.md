# Agent Reference — Command Templates

All scripts use `--repo {{REPO_SLUG}}` internally.

## Rule B — Claiming an issue

```powershell
scripts/claim.ps1 -Issue <n>
```

## Rule C — Working a PR

```powershell
scripts/claim.ps1 -PR <n>
```

## Rule D — Done working

```powershell
scripts/release.ps1 -Issue <n> -Outcome "<outcome>"
# or for a PR:
scripts/release.ps1 -PR <n> -Outcome "<outcome>"
```

## Rule F — Escalation

```powershell
scripts/escalate.ps1 -PR <n>    -Reason "<reason>"
scripts/escalate.ps1 -Issue <n> -Reason "<reason>"
```

The PR form resolves the head SHA automatically and embeds it in the hidden marker
(`<!-- escalated:<headSha> -->`). The issue form uses the marker without a SHA.

## Resume — killed session

```powershell
scripts/resume-ticket.ps1 -Issue <n>
```

Prints the worktree path, current status, and **Next step** from the scratchpad.
If the worktree is gone but the branch was pushed, prints the `git worktree add`
recovery command to restore it.
