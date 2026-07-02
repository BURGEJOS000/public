# Single-prompt setup

Fill in the two blanks, then paste everything below the line into Claude Code,
running in the ROOT OF YOUR NEW PROJECT REPO.

---

Set up my agent-driven GitHub workflow from the exported toolkit at
`<PATH TO "Exported tools" FOLDER>` (this folder may be on a USB drive, a clone of my
public repo, or copied locally — it contains `project-template/`, `user-skills/`,
`optional-stack-skills/`, and `README.md`).

My GitHub repo slug is: `<OWNER/REPO>`

Do the following:

1. Read the toolkit's `README.md` first — it explains every file and lists the
   `{{TOKENS}}` used in `project-template/`.

2. Copy `project-template/` contents into this repo root: `CLAUDE.md`, `agents.md`,
   `.claude/`, `scripts/`, `docs/`, `.github/workflows/`. Do NOT copy `container-root/`
   yet (see step 6). Don't overwrite existing files without showing me a diff first.

3. Replace every `{{TOKEN}}` across the copied files:
   - `{{REPO_SLUG}}` = the repo slug above; `{{GIT_USER}}` = the owner part.
   - `{{PROJECT_NAME}}` = repo name; `{{ENV_PREFIX}}` / `{{PKG_SCOPE}}` = derive
     from the repo name (uppercase / lowercase).
   - `{{WORKTREE_ROOT}}` = the parent directory this repo lives in, if I adopt the
     worktree-container layout (ask me); `{{WORKTREE_ROOT_LOWER}}` = same value
     lowercased with forward slashes.
   - `{{RUNNER_LABEL}}` — leave workflows on `ubuntu-latest` unless I say I have a
     self-hosted runner.
   - Prose blanks in `agents.md` (`{{TECH_STACK_ONE_LINER}}`, `{{TEST_GATE_COMMANDS}}`,
     `{{PROTECTED_PATHS}}`, `{{MIGRATION_POLICY}}`): inspect this repo (package.json,
     CI config, lockfiles) and write accurate values; ask me only if genuinely ambiguous.

4. Adapt the non-token parts:
   - `scripts/run-gate.ps1`: replace the pnpm/turbo commands with this repo's actual
     lint/typecheck/test/build commands.
   - `.claude/hooks/require-codeowners-approval.sh`: set my sensitive paths, or remove
     the hook and its `settings.json` entry if I have none.
   - `.claude/hooks/qa-deploy-reminder.sh`: keep only if my deploys are tag-gated;
     otherwise remove hook + settings entry.
   - If this machine is macOS/Linux, port `scripts/*.ps1` to bash (keep names/flags).

5. Set up GitHub prerequisites via `gh`: create the `in-progress` label, and check that
   at least one milestone matching `M<N> ...` exists (create `M1` if none). Confirm
   `gh auth status` works.

6. Ask me whether I want the worktree-container layout (repo checked out as
   `<container>/main` with feature worktrees as siblings). If yes: move/clone
   accordingly, put `container-root/CLAUDE.md` + `AGENTS.md` (tokens replaced) in the
   container root, and keep the `require-worktree.sh` hook. If no: remove
   `require-worktree.sh` and its `settings.json` entry.

7. Install user-level skills: copy every folder from `user-skills/` into
   `~/.claude/skills/` (don't overwrite newer existing versions). Ask me whether I use
   Clerk and/or Cloudflare; if yes, copy the matching `optional-stack-skills/` folders too.

8. Verify: run `bash .claude/hooks/require-pr-linkage.sh </dev/null` and the other hooks
   with empty input to check they parse; grep the repo for any leftover `{{` tokens;
   list the slash commands now available. Then give me a short summary of what was
   installed and what I should test first (suggest: `/start-ticket` on a scratch issue).

Commit the result on a new branch and open a PR per the newly installed rules — unless
the repo has no remote yet, in which case just commit to main.
