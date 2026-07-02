# run-gate.ps1
# Runs the affected-scoped pre-PR validation gate (same scope as CI's Validate job).
# Exits 0 on full green, 1 on any failure.
#
# Usage:
#   scripts/run-gate.ps1 -Worktree {{WORKTREE_ROOT}}/m4-feat-issue-809

param(
    [Parameter(Mandatory)][string]$Worktree
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path $Worktree)) {
    Write-Error "Worktree not found: $Worktree"
    exit 1
}

Push-Location $Worktree
try {
    # Fresh worktrees have no node_modules; install fast from the pnpm store
    if (-not (Test-Path (Join-Path $Worktree 'node_modules'))) {
        Write-Host "==> node_modules missing -- running pnpm install..."
        pnpm install --frozen-lockfile
        if ($LASTEXITCODE -ne 0) { Write-Error "pnpm install failed"; exit 1 }
    }

    $env:TURBO_SCM_BASE = 'origin/main'

    # Build all workspace packages before the affected gate so that workers tests
    # (*.workers.test.ts) can resolve @{{PKG_SCOPE}}/* package entries. turbo caches
    # unchanged packages, so this is fast after the first run.
    Write-Host "==> building workspace packages (workers test deps)..."
    pnpm exec turbo run build "--filter=!@{{PKG_SCOPE}}/e2e"
    if ($LASTEXITCODE -ne 0) { Write-Error "workspace build failed"; exit 1 }

    Write-Host "==> lint / typecheck / build (affected)"
    pnpm exec turbo run lint typecheck build --affected
    if ($LASTEXITCODE -ne 0) { Write-Error "lint/typecheck/build failed"; exit 1 }

    Write-Host "==> test (affected, e2e excluded)"
    pnpm exec turbo run test "--filter=!@{{PKG_SCOPE}}/e2e" --affected
    if ($LASTEXITCODE -ne 0) { Write-Error "tests failed"; exit 1 }

    Write-Host "==> gate: GREEN"
    exit 0
}
finally {
    Pop-Location
}
