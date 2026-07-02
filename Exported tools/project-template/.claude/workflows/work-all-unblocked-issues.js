export const meta = {
  name: 'work-all-unblocked-issues',
  description: 'Select eligible issues automatically, classify, implement, PR, and merge end-to-end',
  phases: [
    { title: 'Select', detail: 'haiku runs select-issues.ps1 to find eligible unclaimed issues' },
    { title: 'Classify', detail: 'sonnet classifies each issue: complexity, isFeature, needsScratchpad, likelyFiles', model: 'sonnet' },
    { title: 'Implement', detail: 'haiku (low) or sonnet (medium/high) implements end-to-end' },
  ],
}

// args: optional array of issue numbers to override automatic selection.
const WORK_DIR = 'C:\\_git\\{{PROJECT_NAME}}\\main'

// ─── Select schema ───────────────────────────────────────────────────────────
const SELECT_SCHEMA = {
  type: 'object',
  properties: {
    issues: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          number: { type: 'number' },
          title: { type: 'string' },
        },
        required: ['number', 'title'],
      },
    },
  },
  required: ['issues'],
}

// ─── Classify schema ────────────────────────────────────────────────────────
const CLASSIFY_SCHEMA = {
  type: 'object',
  properties: {
    complexity: {
      type: 'string',
      enum: ['low', 'medium', 'high'],
      description: 'low=≤3 files, no migration; medium=multi-file+tests; high=new module, migration, or cross-stack',
    },
    isFeature: {
      type: 'boolean',
      description: 'true if adds user-visible functionality (new screen/endpoint/component). false for observability, tooling, tests, a11y, perf-budgets, docs.',
    },
    needsScratchpad: {
      type: 'boolean',
      description: 'true only if complexity=high OR has a DB migration OR has >5 distinct ACs.',
    },
    likelyFiles: {
      type: 'array',
      items: { type: 'string' },
      description: '2–5 repo-relative file paths most likely to need editing.',
    },
    milestone: {
      type: 'string',
      description: 'Milestone title from the issue (e.g. "M9"). Use "Unknown" if not set.',
    },
    reason: { type: 'string', description: 'One sentence explaining the classification.' },
  },
  required: ['complexity', 'isFeature', 'needsScratchpad', 'likelyFiles', 'milestone', 'reason'],
}

// ─── Result schema ───────────────────────────────────────────────────────────
const RESULT_SCHEMA = {
  type: 'object',
  properties: {
    issue: { type: 'number' },
    pr: { type: ['number', 'null'] },
    status: { type: 'string', enum: ['merged', 'failed'] },
    notes: { type: 'string' },
  },
  required: ['issue', 'pr', 'status', 'notes'],
}

// ─── Prompt builders ─────────────────────────────────────────────────────────

function selectPrompt() {
  return `Run the following PowerShell command from ${WORK_DIR}:

  scripts/select-issues.ps1 -Max 5

The script fetches open issues, filters out claimed/branched/PR'd ones, ranks by priority, and prints a JSON array to stdout. Parse the JSON and return the list of issues. If it outputs '[]' or prints "no eligible issues", return { issues: [] }.`
}

function classifyPrompt(num) {
  return `You are a classifier. Read GitHub issue #${num} and return a structured classification.

Run exactly one command:
  gh issue view ${num} --json number,title,body,labels,milestone

Then classify:
- complexity: "low" = single function/component tweak, ≤3 files changed, no new DB migration.
             "medium" = multi-file feature with new tests, no migration.
             "high" = new module, DB migration, or cross-stack change (API + mobile + shared types).
- isFeature: true if the change adds something a user can see/touch (new screen, new API endpoint, new UI element, new mobile flow). false for: structured logging, load-test tooling, bundle size checks, a11y audits, perf budgets, docs, cron internals, test-suite expansions.
- needsScratchpad: true only when complexity="high" OR the issue body contains a DB migration OR has more than 5 distinct numbered acceptance criteria.
- likelyFiles: 2–5 repo-relative paths most likely to need editing. Use the issue title/body to infer. Common hot-spots:
    - cron/scheduler → apps/api/src/scheduled-cron.ts, apps/api/src/worker.ts
    - snapshot/hub → apps/api/src/snapshot.ts, apps/mobile/src/utils/hubDashboard.ts
    - calendar → apps/api/src/calendar-crypto.ts, apps/mobile/app/(tabs)/trips/[tripId]/connect-calendar.tsx
    - chat/messages/reactions/threads → apps/api/src/messages.ts, apps/mobile/app/(tabs)/trips/[tripId]/chat.tsx
    - polls → apps/api/src/polls.ts, apps/mobile/app/(tabs)/trips/[tripId]/polls.tsx
    - tasks → apps/api/src/tasks.ts, apps/mobile/app/(tabs)/trips/[tripId]/tasks.tsx
    - expenses → apps/api/src/expenses.ts, apps/mobile/app/(tabs)/trips/[tripId]/expenses/
    - auth/tokens → apps/mobile/src/auth/, apps/api/src/auth.ts
    - itinerary → apps/api/src/itinerary.ts, apps/mobile/app/(tabs)/trips/[tripId]/itinerary.tsx
    - notifications → apps/api/src/notifications.ts
    - DB migration → apps/api/migrations/
- milestone: the milestone title from the issue (e.g. "M9", "M19"). "Unknown" if not set.
- reason: one sentence.

Return structured output.`
}

function implementPrompt(num, c) {
  const { isFeature, needsScratchpad, likelyFiles } = c

  const fileHintsBlock = likelyFiles.length > 0
    ? `\n**Start your exploration here** (not exhaustive — follow imports as needed):\n${likelyFiles.map(f => `  - ${f}`).join('\n')}\n`
    : ''

  const scratchpadStep = needsScratchpad
    ? `4. **Create scratchpad**: docs/tickets/issue-${num}.md — copy _template.md, fill Goal/AC/Verification plan. Commit alongside code.`
    : `4. **Skip scratchpad** — narrow scope (complexity=${c.complexity}, needsScratchpad=false). Do not create docs/tickets/issue-${num}.md.`

  const qaStep = isFeature
    ? `   After merge, push QA deploy tag: choose a short slug from the branch name, then run:
     git tag qa-<slug>-${num} && git push origin qa-<slug>-${num}`
    : `   **Skip QA deploy tag** — this is not a user-facing feature (isFeature=false). Do not push any qa-* tag.`

  return `You are working issue #${num} end-to-end in the {{PROJECT_NAME}} monorepo.

Working directory: ${WORK_DIR}
Repo: {{REPO_SLUG}}
${fileHintsBlock}
Follow ALL rules in agents.md and CLAUDE.md exactly.

**CI POLLING RULE**: When waiting for CI (gh pr view --json statusCheckRollup, gh run view), wait a minimum of 45 seconds between each poll. Use Start-Sleep 45 in PowerShell. Do not poll more frequently than this.

Steps:

1. **Read the issue**: gh issue view ${num} --json number,title,body,labels,milestone
2. **Claim it**:
   - gh issue edit ${num} --add-label "agent:active"
   - gh issue comment ${num} --body "claude-interactive ({{GIT_USER}}) claiming this issue."
3. **Create worktree + branch**:
   - Branch: m<N>/<type>/<short-slug> matching the issue's milestone
   - Path: C:\\_git\\{{PROJECT_NAME}}\\<slug>
   - git worktree add C:\\_git\\{{PROJECT_NAME}}\\<slug> -b <branch>
${scratchpadStep}
5. **Implement** all acceptance criteria in the worktree.
6. **Run test gate** (inside the worktree):
   pnpm exec turbo run lint typecheck build --affected
   pnpm exec turbo run test --filter=!@{{PKG_SCOPE}}/e2e --affected
   Fix all failures before proceeding.
7. **Commit** implementation (+ scratchpad if created).
8. **Open PR**: gh pr create — title, body with "Closes #${num}", milestone set, not draft.
9. **Wait for CI** (45s minimum between polls). Merge when all checks pass:
   gh pr merge <N> --squash
10. **Done**:
    gh issue comment ${num} --body "claude-interactive ({{GIT_USER}}) done. PR merged."
    gh issue edit ${num} --remove-label "agent:active"
${qaStep}
11. **Cleanup**: git worktree remove <path> --force && git branch -d <branch>

Return JSON: { issue: ${num}, pr: <number or null>, status: "merged"|"failed", notes: "<brief>" }
`
}

// ─── Main ────────────────────────────────────────────────────────────────────

let orderedIssues

if (Array.isArray(args) && args.length > 0) {
  orderedIssues = args
  log(`Using provided issue list: ${orderedIssues.map(n => '#' + n).join(', ')}`)
} else {
  phase('Select')
  log('Running select-issues.ps1...')
  const selection = await agent(selectPrompt(), {
    label: 'select',
    phase: 'Select',
    model: 'haiku',
    schema: SELECT_SCHEMA,
  })

  if (!selection || selection.issues.length === 0) {
    log('No eligible issues — nothing to do.')
    return []
  }

  orderedIssues = selection.issues.map(i => i.number)
  log(`Selected ${orderedIssues.length} issue(s): ${orderedIssues.map(n => '#' + n).join(', ')}`)
}

const results = []

for (const num of orderedIssues) {
  log(`Classifying #${num}`)
  const c = await agent(classifyPrompt(num), {
    label: `classify:#${num}`,
    phase: 'Classify',
    model: 'sonnet',
    schema: CLASSIFY_SCHEMA,
  })

  if (!c) {
    log(`#${num} → classifier returned null, skipping`)
    results.push({ issue: num, pr: null, status: 'failed', notes: 'classifier null' })
    continue
  }

  log(`#${num} classified: complexity=${c.complexity} isFeature=${c.isFeature} needsScratchpad=${c.needsScratchpad} milestone=${c.milestone} — ${c.reason}`)

  const model = c.complexity === 'low' ? 'haiku' : 'sonnet'
  log(`Starting #${num} (${c.milestone}) with ${model}`)

  const result = await agent(implementPrompt(num, c), {
    label: `#${num}`,
    phase: 'Implement',
    model,
    schema: RESULT_SCHEMA,
  })

  results.push(result || { issue: num, pr: null, status: 'failed', notes: 'agent null' })

  if (result) {
    log(`#${num} → ${result.status}${result.pr ? ' PR #' + result.pr : ''}: ${result.notes}`)
  } else {
    log(`#${num} → agent returned null`)
  }
}

return results
