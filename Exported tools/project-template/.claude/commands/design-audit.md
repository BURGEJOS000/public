---
description: Audit part of the app with a UX/UI/PM design panel, propose a new design/layout for approval, then (only once approved) create a milestone and PR-sized issues.
---

# /design-audit — multi-agent UX/UI/PM design audit → approval → milestone + issues

Encodes the multi-agent design process used for the **M27 trip-planning-flow redesign**: audit the
*current* implementation of a target area, run a design panel (UX + UI + PM) to produce ONE unified
redesign spec, **report it for approval**, and only then create the milestone + PR-sized issues.

## Input

- **Target area** — from the user's message (e.g. `/design-audit the expenses flow`,
  `/design-audit onboarding`, `/design-audit the chat screen`). If omitted, ask which part of the
  app to audit before doing anything else.

## Hard rules (do not violate)

- **This skill PRODUCES A DESIGN AND STOPS FOR APPROVAL.** Do **not** create the milestone, epic, or
  issues until the user explicitly approves the proposed design. Phases 1–3 only; Phase 4 is gated.
- **Critique the ACTUAL current implementation** (with `file_path:line` citations), never a generic
  idea of the app. A panelist who hasn't read the real code is worthless.
- **Model policy:** design-panel sub-agents run on **Sonnet**; the synthesis step runs on **Opus**
  (the hardest reasoning — merging conflicting critiques into one buildable spec).
- **Respect existing constraints.** Read `CLAUDE.md`, `agents.md`, and project memory first; carry
  the real product constraints into the panel context (e.g. advisory-not-blocking, additive
  migrations only, must work on web + native, login-required, reuse existing primitives).

## Procedure

### Phase 1 — Audit the current implementation

Delegate to an **Explore** sub-agent (read-only). Have it map the target area thoroughly with
`file_path:line` citations:

- Screens / routes, components, the relevant API handlers (`apps/api/src/worker.ts`), data model,
  and navigation/layout for the area.
- How state flows (e.g. the `TripRoomSnapshot` pattern) and what's derived vs persisted.
- Concrete **UX rough edges** the panel should attack (redundancy, ambiguous navigation, dead ends,
  inconsistent gating, anything confusing).
- Related **user feedback / issues** (`gh issue list --search ...`) and the visual design tokens
  (colors/typography) so UI recommendations fit the brand.

Condense the agent's report into a single **CONTEXT** string: the conceptual model, the current
implementation, the user feedback that motivates the redesign, the known rough edges, and the hard
constraints. This CONTEXT is given verbatim to every panelist.

### Phase 2 — Design panel (Workflow tool)

Call the **Workflow** tool with a 2-phase script. Panel agents run in parallel (Sonnet); synthesis
runs after (Opus). Scale the panel to the work — at minimum **3 UX + 2 UI + 2 PM**:

- **UX** lenses: (a) information architecture & navigation, (b) first-run / onboarding, (c)
  collaborative / interaction mechanics.
- **UI** lenses: (a) visual hierarchy & component design, (b) responsive layout & design-system
  consistency.
- **PM** lenses: (a) scope / sequencing / success metrics, (b) data-model & state coherence.

Give each panelist the full CONTEXT + a focused brief and force structured output:

```
PANELIST_SCHEMA = {
  type: 'object', additionalProperties: false,
  required: ['role','topProblems','proposals','risks'],
  properties: {
    role: { type:'string' },
    topProblems: { type:'array', minItems:3, maxItems:7, items:{ type:'string' } },
    proposals: { type:'array', minItems:3, maxItems:10, items:{
      type:'object', additionalProperties:false,
      required:['title','change','rationale','priority'],
      properties:{
        title:{type:'string'},
        change:{type:'string'},      // concrete: screens/components/interactions/data rules an engineer can build
        rationale:{type:'string'},   // tie to user feedback or a UX principle
        priority:{ type:'string', enum:['must','should','could'] } } } },
    risks: { type:'array', items:{ type:'string' } } } }
```

Then a single **synthesis** agent (Opus, effort high) merges all critiques into ONE buildable spec.
It must resolve conflicts by *deciding* (and noting why), honor every piece of user feedback and the
hard constraints, and emit:

```
SPEC_SCHEMA = {
  type:'object', additionalProperties:false,
  required:['northStar','principles','keyDecisions','workItems','metrics','openQuestions'],
  properties:{
    northStar:{ type:'string' },                 // one paragraph: what the redesigned area should feel like
    principles:{ type:'array', items:{type:'string'} },
    keyDecisions:{ type:'array', items:{          // the model/coherence/canonical decisions that resolve the conflicts
      type:'object', additionalProperties:false, required:['decision','why'],
      properties:{ decision:{type:'string'}, why:{type:'string'} } } },
    workItems:{ type:'array', minItems:5, maxItems:16, items:{   // PR-sized, dependency-ordered
      type:'object', additionalProperties:false,
      required:['id','title','summary','rationale','acceptanceCriteria','touches','size','priority','dependsOn','codeAreas'],
      properties:{
        id:{type:'string'},                        // short slug
        title:{type:'string'},
        summary:{type:'string'},
        rationale:{type:'string'},                 // which feedback/problem it solves
        acceptanceCriteria:{ type:'array', minItems:3, items:{type:'string'} },
        touches:{ type:'string', enum:['mobile-ui','api','api+migration','mobile+api','shared-types','docs'] },
        size:{ type:'string', enum:['S','M','L'] },
        priority:{ type:'string', enum:['must','should','could'] },
        dependsOn:{ type:'array', items:{type:'string'} },   // ids of other workItems
        codeAreas:{ type:'array', items:{type:'string'} } } } },
    metrics:{ type:'array', items:{type:'string'} },
    openQuestions:{ type:'array', items:{type:'string'} } } }
```

The Workflow returns the spec. Read the full result (the notification truncates — read the task
output file).

### Phase 3 — Report for approval  ⛔ STOP HERE

Present a **concise** summary to the user, NOT the raw JSON:

- The **north star** + the key decisions / the proposed new layout.
- The **work-item list**: for each, `title · size · priority · what feedback/problem it solves`.
- Any open questions worth flagging.

Then **stop and ask for approval** (use `ExitPlanMode` if in plan mode, otherwise ask a direct
yes/no). Do **not** create a milestone or issues yet. If the user requests changes, iterate on the
spec (re-run synthesis or adjust) and re-present.

### Phase 4 — On approval: milestone + issues

Only after the user explicitly approves:

1. **Milestone.** Pick the next free number: `gh api 'repos/:owner/:repo/milestones?state=all&per_page=100' --jq '.[].title'`. Create `M<N>` (`gh api repos/:owner/:repo/milestones -f title="M<N>" -f state="open" -f description="<area> redesign — <one line>"`). The branch prefix `m<N>` is CI-enforced (`.github/workflows/branch-naming.yml`) so the milestone title MUST start with `M<N>`.
2. **Epic.** Create a tracking issue (north star + principles + a work-item table) on the milestone.
3. **Per-work-item issues.** One issue each, on the milestone, with labels `priority:p1` (must) or
   `priority:p2` (should/could) + `enhancement`. Body = summary, rationale, an acceptance-criteria
   checklist, the touches/size/priority/dependsOn line, code areas, and a verification note
   (`pnpm exec turbo run lint typecheck build --affected` + `test --filter=!@{{PKG_SCOPE}}/e2e --affected`).
   Reference the epic (`Part of #<epic>`). Record the slug→issue-number mapping.
4. **Report** the milestone + epic + issue numbers. Building the issues is a **separate** step (e.g.
   `/work-issue`, `/work-all-unblocked-issues`, or a manual build pass) — this skill stops at a
   filed, approved backlog.

## Notes

- Keep work items **PR-sized and file-aware** so they build with minimal merge conflict; in the
  report, flag which items touch the same hot shared files (those can't be parallelized safely).
- Eventual PR branches: `m<N>/<type>/<slug>`; every PR needs `Closes #<n>` + the milestone
  (`require-pr-linkage.sh`); squash-merge only after green CI.
- This skill is the **design + backlog** half. It deliberately does not implement — that keeps the
  human approval gate between "proposed design" and "code on main".
