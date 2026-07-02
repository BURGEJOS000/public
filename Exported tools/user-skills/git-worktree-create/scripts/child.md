# Child skills extracted from git-worktree-create

## Child skills

| Skill | Path |
|-------|------|
| git-branch-create | [SKILL.md](../../git-branch-create/SKILL.md) |

## Extracted: Workflow (workflow)

### 1. Ticket identifier and branch name

Require a **ticket / issue id** from the user message (examples: `PROJ-123`, `#42`, `github:owner/repo#42`, `ENG-9`).

If missing, ask once for the id before proceeding.

**Derive `<branch>`** using the same rules as [/git-branch-create](../../git-branch-create/SKILL.md) **§ Workflow steps 2–3** (ticket key as prefix, informational `<info-slug>`, repo branch conventions, optional `gh issue view` title). Default when no convention is clear: `<ticket-slug>-<info-slug>` (e.g. `PROJ-123` + oauth work → `proj-123-add-oauth`; ticket only → `proj-123` or `proj-123-<from-issue-title>`).

If the user gave an explicit full branch name, use it after validating (no spaces, no `..`, no leading/trailing `/`).

Show the proposed `<branch>` before creating when style is ambiguous, a suffix came from an issue title the user did not mention, or a name collision is possible.

### 2. Establish context

From the **main** repo (where the user invoked the skill — typically the primary checkout):

```bash
git rev-parse --show-toplevel
git branch --show-current
git status -sb
git remote -v
git worktree list
```

| Check | Action |
|-------|--------|
| Not a git repo | Stop; report. |
| Bare repo | Stop; worktrees require a non-bare repo with a working tree. |
| Detached HEAD in primary checkout | Allowed; worktree creation does not require a branch on the primary checkout. |
| Dirty tree on primary | Note it; worktree add does not require a clean primary tree unless `git worktree add` fails because of it. |

### 3. Resolve `<base>` (integration branch)

1. `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null` → strip `refs/remotes/origin/`
2. Else `origin/main` or `origin/master`
3. Else local `main` or `master`
4. If unclear, ask the user

Fetch the latest integration ref:

```bash
git fetch origin <base>
```

Use `origin/<base>` as the start point for a **new** branch.

### 4. Resolve worktree path

**Prefer an existing repo convention:** if `git worktree list` shows paths under `.worktrees/` or a consistent sibling pattern, follow that for new worktrees.

**Default (sibling directory):**

```bash
# Bash — derive default path
REPO_ROOT="$(git rev-parse --show-toplevel)"
REPO_NAME="$(basename "$REPO_ROOT")"
PARENT="$(dirname "$REPO_ROOT")"
WT_PATH="$PARENT/${REPO_NAME}-<ticket-slug>"
```

**PowerShell:**

```powershell
$RepoRoot = git rev-parse --show-toplevel
$RepoName = Split-Path -Leaf $RepoRoot
$Parent = Split-Path -Parent $RepoRoot
$WtPath = Join-Path $Parent "$RepoName-<ticket-slug>"
```

**Alternate default** (when the user asks for in-repo worktrees or the repo already uses it):

`<repo-root>/.worktrees/<ticket-slug>` — create `.worktrees` only if it does not exist.

If the user named a path, use it (absolute or relative to repo root). Resolve to an absolute path before `git worktree add`.

| Check | Action |
|-------|--------|
| Path exists and is not empty | Stop; do not delete or reuse without explicit user direction. |
| Path already registered as a worktree | Stop; print `git worktree list` row and the branch checked out there. |
| Path is inside another worktree's checkout | Avoid; pick a sibling or `.worktrees/<ticket-slug>` instead. |

### 5. Branch and worktree

Let `<branch>` be the resolved branch name and `<wt-path>` the worktree directory.

**A. Branch does not exist** — create branch at latest `origin/<base>`:

```bash
git worktree add -b <branch> <wt-path> origin/<base>
```

**B. Branch exists and is not checked out anywhere** — attach worktree:

```bash
git worktree add <wt-path> <branch>
```

**C. Branch exists and is checked out in another worktree** — stop; show:

```bash
git worktree list
git branch -vv | grep <branch>
```

Do not use `git worktree add --force` unless the user explicitly requested forcing a duplicate checkout (rare; warn about conflicts).

**D. Branch exists locally but tracking is wrong** — still use (B); do not rewrite the branch unless the user asks to reset it to `origin/<base>`.

After add:

```bash
git worktree list
git -C <wt-path> status -sb
git -C <wt-path> branch --show-current
git -C <wt-path> log -1 --oneline
```

### 6. Switch workspace (Cursor MCP)

When the **cursor-app-control** MCP server is available (see [adapters/cursor.md](../../../../adapters/cursor.md)):

1. Read the `move_agent_to_root` tool schema before calling.
2. Unless the user asked to stay in the primary checkout, call **CallMcpTool**:
   - **server:** `cursor-app-control`
   - **toolName:** `move_agent_to_root`
   - **arguments:** `{ "rootPath": "<absolute-wt-path>" }` (use the resolved absolute path from step 4)

Use **`move_agent_to_cloned_root`** only when the target is a verbatim sibling clone already on the agent's branch (e.g. `cursorfs-clone`). For paths created with `git worktree add`, use **`move_agent_to_root`**.

If MCP is unavailable or the call fails, state the absolute `<wt-path>` and that the user can open it in the IDE; worktree creation still succeeded.

### 7. Optional follow-ups (offer, do not run unless asked)

| User may want | Skill / action |
|---------------|----------------|
| Branch only in the current checkout (no worktree) | `/git-branch-create <id>` |
| Local ticket notes | `/scratch <id>` to create or open `.scratch/<slug>.md` |
| Work in the new tree | §6 MCP move, or open `<wt-path>` manually |
| First commit later | `/git-commit` from inside the worktree |
| Push and PR | `/git-push`, then `/git-pr` |

## References

- **git-branch-create**: `skills/git/git-branch-create/SKILL.md`
