---
name: seph-migrate-to-graphql
description: >
  Analyze a repository (by URL, name, or search term) and generate a recommended GraphQL schema for migrating the service to GraphQL. Use when: (1) user wants to migrate a service to GraphQL, (2) user asks "how do I GraphQL-ify this service", (3) user wants to see a GraphQL schema for a REST API, (4) user asks about GraphQL migration strategy for a repository.
version: 3.1.0
user-invocable: true
model: claude-opus-4-7
effort: xhigh
temperature: 0
allowed-tools: [mcp__github__*, mcp__apollo-knowledge__*, mcp__apollo-graph-data__*, "Bash(rover *)", "Bash(git *)", "Bash(mkdir *)", "Bash(cd *)", "Bash(cp *)", "Bash(rm *)", "Bash(mv *)", "Bash(cat *)", "Bash(echo *)", "Bash(find *)", "Bash(grep *)", "Bash(sed *)", "Bash(date *)", "Bash(jq *)", "Bash(wc *)", "Bash(shasum *)", "Bash(sha256sum *)", "Bash(awk *)", "Bash(ls *)", "Bash(comm *)", "Bash(sort *)", "Bash(head *)", "Bash(tail *)", Read, Write, Edit, Glob, Grep, Task, WebFetch, WebSearch, Skill, Agent]
---

# Migrate Service to GraphQL — Orchestrator

## SKILL_ROOT — Path Resolution

**CRITICAL — Resolve FIRST before any other step.**

Set `SKILL_ROOT` to the absolute path of the directory containing this SKILL.md. You (Claude Code) know the absolute path of the SKILL.md you loaded — use its parent directory. The user's working directory is the **target repository**, not the skill directory.

```bash
export SKILL_ROOT="<absolute-path-of-this-SKILL.md's-parent-directory>"
```

Use `$SKILL_ROOT` for skill-internal resources:
- `$SKILL_ROOT/context/` — skill-internal reference docs (framework-layouts, output-manifest, pipeline-state-schema, self-correction-audit-checklist)
- `$SKILL_ROOT/.cache/` — runtime caches (supergraph SDL fetched via rover, repo analysis cache, sync metadata) — gitignored
- `$SKILL_ROOT/templates/` — migration templates, framework boilerplate
- `$SKILL_ROOT/commands/graphql/` — standalone slash command definitions (legacy)

Use `~/.claude/agents/_reference/_shared/graphql/` for **GraphQL governance** (federation rules, entity registry, schema standards, standard components). These files live in `sephora-enterprise-context` and are synced to `~/.claude/agents/_reference/_shared/graphql/` by that repo's session-start hook. The migration skill READS them; it never writes them.

Use `$PWD` / `$OUT_DIR` for target repo output only.

## Architecture

This skill orchestrates a **9-stage sequential pipeline** of specialized agents. Each agent is defined in `agents/sephora-gql-*.md` with its own reference data in `agents/_reference/sephora-gql-*/`. The stage registry is at `agents/_contracts/gql-migration-stage-registry.json`.

### Pipeline Overview

```
Stage 1:   sephora-gql-repo-discovery        → Repo discovery + graph context sync                      👁
Stage 2:   sephora-gql-codebase-analyzer      → REST/GraphQL/OpenAPI analysis + entity candidates        ⏸ BLOCKING
Stage 2.5: (orchestrator-only)                → Subgraph topology decision (split vs monolith)           ⏸ BLOCKING (conditional)
Stage 3:   sephora-gql-schema-generator       → Schema generation (26 rules, anti-hallucination)         ⏸ BLOCKING
                                                  → fans out N times when topology = SPLIT
Stage 4:   sephora-gql-schema-validator       → 16-rule validation + composition check                   [GATE] + 👁
Stage 5:   sephora-gql-code-generator         → Resolvers, DataLoaders, error formatting, tracing
Stage 6:   sephora-gql-test-generator         → Federation + performance + executable tests
Stage 7:   sephora-gql-migration-planner      → Roadmap, REST mapping, deprecation, client impact        ⏸ BLOCKING
Stage 8:   sephora-gql-security-analyzer      → PII/CCPA/PCI-DSS + cost/performance analysis             ⏸ BLOCKING
Stage 9:   sephora-gql-quality-gate           → Final validation + self-correction audit                 [GATE] + 👁
```

**Gate stages** (4, 9) block pipeline advancement on failure. Stage 4 supports up to 3 retry attempts with schema fixes between retries.

**Human review checkpoints** (👁 informational, ⏸ blocking) — see "Human Review Gates" section below. The orchestrator MUST NOT silently advance past a ⏸ gate.

## Ground Rules

- Check graph context freshness FIRST (auto-sync if > 24 hours old)
- Load entity registry AFTER freshness check — authoritative source for entity ownership
- Federation 2 field extensions WITHOUT pre-declaration in owning subgraph
- Output to working directory as `{repo-name}-graphql-migration/` (NOT /tmp)
- **STRICT SEQUENTIAL EXECUTION**: Execute stages in exact order. DO NOT parallelize.
- **HUMAN REVIEW GATES ARE MANDATORY** — see "Human Review Gates" section below. Orchestrator MUST NOT silently advance past a ⏸ gate.
- Each agent receives `$SKILL_ROOT` so it can access shared context/graph_context files

## Human Review Gates

This pipeline runs in **always-on review mode** — 4 blocking gates require explicit human approval before advancement, plus 3 lightweight informational checkpoints. Pattern matches the `seph-sdlc` doer-reviewer convention used elsewhere in this org.

| After Stage | Type | Reviewer | What's reviewed |
|---|---|---|---|
| 0 — Resume detection | ⏸ **conditional** | invoker | resume from prior state, re-run a stage, or restart fresh (only fires when `pipeline-state.json` exists) |
| 1 — Repo Discovery | 👁 show & continue | anyone | repo + domain confirmation |
| 2 — Codebase Analysis | ⏸ **BLOCKING** | tech lead, domain owner | entity candidates, endpoint inventory, owned/extended/referenced classification |
| 2.5 — Subgraph Topology | ⏸ **BLOCKING (conditional)** | GraphQL architect, EM | choose monolith subgraph vs split into N subgraphs (only when analyzer recommends SPLIT or MONOLITH-WITH-CAVEAT) |
| 3 — Schema Generation | ⏸ **BLOCKING** | GraphQL architect, consuming-team lead | field naming, boundaries, directives, nullability, deprecations |
| 4 — Validator | 👁 show & continue | architect | diff of auto-fixes applied |
| 7 — Migration Planner | ⏸ **BLOCKING** | EM + client teams | roadmap, deprecation timeline, breaking changes |
| 8 — Security Analyzer | ⏸ **BLOCKING** | security/privacy | PII, CCPA, PCI-DSS, auth recommendations |
| 9 — Quality Gate | 👁 show & continue | stakeholders | final delivery summary |

> **Pause option**: every gate above (BLOCKING and SHOW & CONTINUE alike) presents a `"Pause — resume later"` option alongside Approve/Reject/Continue. Pause writes the state file and exits cleanly. Re-invocation auto-detects the state and offers to resume.

### ⏸ BLOCKING gate protocol (Stages 2, 3, 7, 8)

After the stage's agent returns, the orchestrator:

1. Presents a concise summary of the agent's output (stage-specific bullets — see each stage section below)
2. **Updates `pipeline-state.json`** — marks the stage's agent run as complete with `gate_decision: "pending"` (see "Auto-Resume & Pause-and-Resume Protocol" below)
3. Calls `AskUserQuestion` with:
   - `header`: `"Stage N review"` (≤12 chars)
   - `question`: `"Approve Stage N output and proceed to Stage N+1?"`
   - `options`:
     - `"Approve"` (Recommended) — proceed to next stage
     - `"Reject — provide feedback"` — capture user's free-text feedback
     - `"Pause — resume later"` — clean exit; user can re-invoke later to resume from this point
4. **On Reject**: re-spawn the same stage's agent. Append this line to the original prompt:
   `ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <feedback>`
   Then repeat steps 1-3. Do NOT advance to Stage N+1 until the user explicitly Approves.
5. **On Approve**: update `pipeline-state.json` with `gate_decision: "approved"` + `approved_at: <ISO-8601>`, then proceed to next stage.
6. **On Pause**: update `pipeline-state.json` with `gate_decision: "paused"` + `paused_at: <ISO-8601>`, print a one-line "Paused at Stage N — re-invoke `/seph-migrate-to-graphql {repo}` to resume" message, and exit cleanly. All stage outputs already written to disk are preserved.

### 👁 SHOW & CONTINUE protocol (Stages 1, 4, 9)

After the stage's agent returns, the orchestrator:

1. Prints a one-paragraph summary inline (stage-specific bullets — see each stage section below)
2. **Updates `pipeline-state.json`** — marks the stage as complete with `gate_decision: "auto-continued"` (or `"paused"` if the user chooses Pause below)
3. Calls `AskUserQuestion` with:
   - `header`: `"Stage N"` (≤12 chars)
   - `question`: `"Continue to Stage N+1?"`
   - `options`:
     - `"Continue"` (Recommended) — proceed to next stage
     - `"Pause — resume later"` — clean exit; user can re-invoke later to resume

   **Exception**: if the previous stage's `gate_decision` was `"approved"` within the last 60 seconds AND the current SHOW & CONTINUE summary contains no warnings/caveats, the orchestrator MAY skip the prompt and auto-continue (to avoid friction during a continuous run). The state file is still updated with `gate_decision: "auto-continued"`.
4. **On Continue**: proceed to next stage.
5. **On Pause**: same exit semantics as the BLOCKING-gate Pause option.

### Stages without review gates (5, 6) — silent state checkpoint

Stages 5 (code generation) and 6 (test generation) have no human review widget. After each completes, the orchestrator:

1. Updates `pipeline-state.json` with `status: "completed"`, `completed_at: <ISO-8601>`, `gate_decision: "no-gate"`
2. Prints a one-line completion message (`Stage N complete — N files written to <path>/`)
3. Proceeds to the next stage WITHOUT prompting

If the user wants to pause between Stage 5 and Stage 6 (or between Stage 6 and Stage 7), they hit `Esc`. The state file already records the completed stage, so re-invocation will resume cleanly.

## Auto-Resume & Pause-and-Resume Protocol

This pipeline is **resumable**. Every stage end writes a state file at `<OUT_DIR>/pipeline-state.json`. On re-invocation, the orchestrator detects existing state and offers to resume from the last completed stage. Users can also pause explicitly at any review gate (option appears alongside Approve/Reject/Continue).

### State file: `<OUT_DIR>/pipeline-state.json`

Schema authoritatively defined at `$SKILL_ROOT/context/pipeline-state-schema.md`. Minimal shape:

```json
{
  "version": 1,
  "skill_version": "<from $SKILL_ROOT/SKILL.md frontmatter>",
  "repo": "org/repo",
  "subgraph_name": "cart-checkout-service",
  "out_dir": "/abs/path/to/<repo>-graphql-migration",
  "started_at": "2026-05-07T18:00:00Z",
  "last_updated_at": "2026-05-07T19:30:00Z",
  "current_stage": 5,
  "stages": {
    "1": {"status": "completed", "agent": "sephora-gql-repo-discovery", "started_at": "...", "completed_at": "...", "gate_decision": "auto-continued"},
    "2": {"status": "completed", "agent": "sephora-gql-codebase-analyzer", "completed_at": "...", "gate_decision": "approved", "approved_at": "..."},
    "3": {"status": "completed", "agent": "sephora-gql-schema-generator", "completed_at": "...", "gate_decision": "approved", "approved_at": "...", "iteration_count": 2},
    "4": {"status": "completed", "agent": "sephora-gql-schema-validator", "completed_at": "...", "gate_decision": "auto-continued", "validation_status": "PASS-WITH-CROSS-TEAM-CAVEAT"},
    "5": {"status": "in_progress", "agent": "sephora-gql-code-generator", "started_at": "..."},
    "6": {"status": "pending"},
    "7": {"status": "pending"},
    "8": {"status": "pending"},
    "9": {"status": "pending"}
  },
  "cross_team_blockers": []
}
```

`status` values: `pending` | `in_progress` | `completed` | `failed` | `paused`
`gate_decision` values: `pending` | `approved` | `rejected` | `paused` | `auto-continued` | `no-gate`

The orchestrator MUST write this file atomically (write to `pipeline-state.json.tmp` then rename) so a crash mid-update doesn't corrupt resume state.

### Stage 0 resume detection (runs BEFORE Stage 1)

Before invoking any agent, the orchestrator:

1. Computes `OUT_DIR` from the repo identifier (same logic as Stage 1).
2. Checks for `<OUT_DIR>/pipeline-state.json`.
3. **If state file exists AND `last_updated_at` is within 30 days**:
   - Read the file. Identify `current_stage` and the most recent `gate_decision`.
   - Print a summary: `Found in-progress migration for {repo} started {started_at}. Stages 1-{N} completed. Last action: Stage {M} {gate_decision} at {timestamp}.`
   - If any `cross_team_blockers[]` are populated, list them.
   - Call `AskUserQuestion`:
     - `header`: `"Resume?"`
     - `question`: `"How do you want to handle the existing migration state?"`
     - `options`:
       - `"Resume from Stage {M+1}"` (Recommended) — continue from the next pending stage
       - `"Re-run Stage {M}"` — discard last stage outputs, re-spawn that stage's agent
       - `"Restart from beginning"` — rename `<OUT_DIR>` to `<OUT_DIR>.archived-{timestamp}` and start fresh
       - `"Resume from a specific stage"` — follow-up `AskUserQuestion` to pick stage 1-9
4. **If state file exists but is older than 30 days**: warn the user and offer the same options PLUS a default toward "Restart from beginning" (the supergraph and entity registry have likely changed materially in 30 days).
5. **If state file does not exist**: proceed to Stage 1 fresh; create `<OUT_DIR>/pipeline-state.json` with `current_stage: 1`, all stages `status: "pending"`, and the chosen identifiers populated.

### Pause semantics (clean-exit guarantees)

When a user selects "Pause — resume later" at any gate:

1. The orchestrator finishes the in-flight state-file write (already done before the gate prompt — agent outputs are on disk).
2. Updates `gate_decision: "paused"` + `paused_at: <ISO-8601>` for the current stage.
3. Prints a structured exit message:

   ```
   ⏸ Paused at Stage N (after {agent-name}).

   Outputs preserved in: <OUT_DIR>/
   State file:           <OUT_DIR>/pipeline-state.json

   To resume, re-invoke:
     /seph-migrate-to-graphql {original_repo_arg}

   At resume time you'll be offered "Resume from Stage N+1" (recommended)
   or "Re-run Stage N" if you want to redo it with new feedback.
   ```
4. Exits cleanly. The next Claude Code response is empty (no further tool calls). User can close the session or do other work.

### Resume guarantees and pitfalls

- **Schema/source drift**: if the source repo's default branch has new commits since `started_at`, Stage 1's freshness check at re-entry will warn and offer to re-run from Stage 1.
- **Skill version drift**: if `skill_version` in the state file differs from the current skill version, the orchestrator warns and recommends reviewing affected stages (e.g., Rule 48 was added in v3.x; pre-v3.x state files may need Stage 5 re-run for compliance).
- **Cross-team blocker carry-forward**: `cross_team_blockers[]` from the state file are re-loaded and passed to Stages 7, 8, 9 on resume — they don't need to be re-detected.
- **Iteration count**: gates that loop (Reject → re-spawn) record `iteration_count` per stage so resume can continue from the latest iteration without losing prior feedback context.
- **Concurrent re-invocation**: the state file is single-writer. Two simultaneous `/seph-migrate-to-graphql` invocations on the same `OUT_DIR` will race; the orchestrator MUST detect a fresh `last_updated_at` (< 60 seconds) and refuse to start a parallel run, instructing the user to wait or use a different `OUT_DIR`.

## Execution Checklist

Before delivery, verify all items:

- [ ] Graph context freshness checked (auto-sync if > 24 hours old)
- [ ] Entity registry loaded and ownership validated (not guessed)
- [ ] Supergraph schema loaded
- [ ] `/validate-standard-components` executed and PASSED
- [ ] ALL enum values use SCREAMING_SNAKE_CASE
- [ ] ALL identifier fields use ID scalar
- [ ] Standard scalars from standard-components.md used strictly
- [ ] Federation 2 syntax (NO @external, NO extend type)
- [ ] Composition validation completed (schema composes with supergraph)
- [ ] Framework code generated with anti-hallucination validation
- [ ] Reference resolvers correct (owned: MANDATORY, extended: OPTIONAL, referenced: NONE)
- [ ] DataLoaders implemented for N+1 prevention
- [ ] Output in working directory (NOT /tmp)
- [ ] MCP-rich descriptions on all operations
- [ ] **Rule 48 — Version Floor Compliance**: generated build manifest at-or-above every "Sephora Version Constraints" floor in `context/schema-standards.md`. For Java: JDK ≥ 21.0.4, Spring Boot ≥ 3.3.0, DGS ≥ 10.0.4 AND < 11.0.0, federation-graphql-java-support ≥ 5.2.0, Maven ≥ 3.9.9. **Inheriting source-repo legacy versions (Java 17, DGS 8.x, Spring Boot 3.1.x) is a hard FAIL — the migration's job is to UPGRADE, not preserve legacy.**
- [ ] **`pipeline-state.json` maintained at every stage end** — atomically written; `current_stage`, per-stage `status`, `gate_decision`, `started_at`/`completed_at`/`approved_at`/`paused_at` timestamps populated as documented in `context/pipeline-state-schema.md`. Required for auto-resume to work cleanly across sessions.
- [ ] **Standard component proposals emitted for every promotable candidate** — Stage 9 emits one `standards_proposals/STANDARD-COMPONENT-PROPOSAL-{Name}.md` file per candidate with status `PROMOTE-NOW`, `DEFERRED-OWNERSHIP`, or `CONSIDER-LATER`. NOT-RECOMMENDED candidates (domain-local discriminators) are NOT emitted as separate files — they appear only in the roll-up audit table at `09-quality-gate/standard-component-proposals.md`. The roll-up shows a status-distribution histogram for ALL candidates evaluated. **A migration that emits 0-1 proposal files when the schema introduces 5+ custom non-domain-local types is a red flag — investigate and rerun Stage 9 if needed.**

---

## Orchestration Process

### Stage 0: Parse User Input + Resume Detection

**Step 0a — Parse identifier**: Extract repository identifier from user input:
- **URL**: `https://github.com/org/repo` → extract owner/repo
- **Name**: `org/repo` → use directly
- **Search term**: `"authentication service"` → search GitHub orgs

**Step 0b — Compute `OUT_DIR`**: `<cwd>/<repo-name>-graphql-migration/` (no clone yet — Stage 1 does that).

**Step 0c — Resume detection**: Execute the protocol described in "Auto-Resume & Pause-and-Resume Protocol § Stage 0 resume detection" above. Possible outcomes:
- **No state file** → fall through to Stage 1 (fresh run); create initial state file
- **Resume from Stage M+1** → skip Stages 1..M entirely; load their outputs from disk; jump to Stage M+1 with the original prompt structure (state file's `repo`, `subgraph_name`, etc. provide identifier context)
- **Re-run Stage M** → skip Stages 1..M-1; re-spawn Stage M's agent (use same prompt structure as the initial run); the state file's prior `gate_decision` is overwritten
- **Restart from beginning** → archive existing `<OUT_DIR>` (rename to `<OUT_DIR>.archived-<timestamp>`); create fresh state file; proceed to Stage 1
- **Resume from a specific stage** → skip Stages 1..M-1 (M = chosen stage); spawn that stage's agent; require that prior stages' outputs exist on disk (else WARN and offer to re-run earlier stages first)

**Step 0d — Concurrency guard**: If state file exists AND `last_updated_at` is within the last 60 seconds, refuse to start: another `/seph-migrate-to-graphql` invocation may be running against this `OUT_DIR`. Print the conflict and exit.

### Stage 1: Repository Discovery & Graph Context

Spawn agent: `sephora-gql-repo-discovery`

```
Agent({
  subagent_type: "sephora-gql-repo-discovery",
  prompt: "Discover repository '{repo_identifier}'. SKILL_ROOT={skill_root}. Access repo via GitHub MCP, check graph context freshness at $SKILL_ROOT/.cache/.metadata.json, sync if >24h old, load entity registry and supergraph schema. Return entity ownership map and repo metadata."
})
```

**👁 CHECKPOINT — Stage 1**

Print a one-paragraph summary inline:
- Repo URL + default branch
- Detected language / framework
- Entity-registry domain match (which subgraph this service maps to)
- Graph context freshness (synced now / cached, age in hours)

Proceed to Stage 2 without prompting. (User can interrupt.)

**Output consumed by**: Stage 2 (repo path, entity registry)

### Stage 2: Codebase Analysis

Spawn agent: `sephora-gql-codebase-analyzer`

```
Agent({
  subagent_type: "sephora-gql-codebase-analyzer",
  prompt: "Analyze codebase at '{repo_path}'. SKILL_ROOT={skill_root}. Detect spec type (GraphQL/OpenAPI/code), extract endpoints and data models, identify entity candidates against entity registry, discover migration coordination needs, detect scalar/enum opportunities. Write analysis to output directory."
})
```

**⏸ HUMAN REVIEW GATE — Stage 2** (BLOCKING)

After agent returns, present this summary to the user:
- Spec type detected (GraphQL / OpenAPI / code-derived)
- Number of REST endpoints found (with a few representative examples)
- Entity candidates with classification: **owned** / **extended** / **referenced** (validated against entity registry — flag any guesses)
- Scalar/enum opportunities (count + examples)
- Migration coordination needs (which other subgraphs/teams are affected)
- **Subgraph split verdict** from `SUBGRAPH-SPLIT-RECOMMENDATION.md`: MONOLITH | MONOLITH-WITH-CAVEAT | SPLIT (and signal count)

Then call `AskUserQuestion`:
- header: `"Stage 2 review"`
- question: `"Approve Stage 2 analysis and proceed to Schema Generation?"`
- options: `"Approve"` (Recommended) | `"Reject — provide feedback"`

On Reject: re-spawn `sephora-gql-codebase-analyzer` with the original prompt PLUS:
`ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <feedback>`
Repeat the gate. Do NOT advance to Stage 2.5 until approved.

**Output consumed by**: Stage 2.5 (split recommendation), Stage 3 (analysis results, entity candidates)

### Stage 2.5: Subgraph Topology Decision (orchestrator-only, conditional)

This is an orchestrator-only gate — no agent is spawned. Read `{out_dir}/SUBGRAPH-SPLIT-RECOMMENDATION.md` written by Stage 2.

**Skip this gate entirely** when verdict is `MONOLITH` (single signal or none). Set `subgraph_topology = monolith` and proceed to Stage 3.

**⏸ HUMAN REVIEW GATE — Stage 2.5** (BLOCKING — fires only when verdict is `SPLIT` or `MONOLITH-WITH-CAVEAT`)

Present this summary to the user:
- Verdict and signal count (e.g., "SPLIT — 4/6 signals matched")
- Bulleted list of matched signals (the `[x]` items from the file)
- For each proposed subgraph: name, owned entities, endpoint count, source paths, recommended repo/module
- Inter-subgraph references (which references cross proposed boundaries)
- Recommended migration ordering

Then call `AskUserQuestion`:
- header: `"Subgraph split"`
- question: `"This service shows N/6 split signals. Split into N subgraphs as recommended, or migrate as a single monolith subgraph?"`
- options:
  - `"Split into N subgraphs (Recommended)"` — ALWAYS the Recommended option when this gate fires (true for both `SPLIT` and `MONOLITH-WITH-CAVEAT` verdicts). List subgraph names in the description.
  - `"Continue as monolith subgraph"` — single subgraph for the whole repo. Always available, never marked Recommended.

Persist the user's choice to `{out_dir}/SUBGRAPH-TOPOLOGY-DECISION.json`:

```json
{
  "topology": "monolith",   // or "split"
  "decided_by": "human",
  "decided_at": "<ISO-8601>",
  "subgraphs": [
    { "name": "<kebab-case>", "owned_entities": [...], "endpoint_paths_glob": [...] }
  ]                          // single entry when monolith; N entries when split
}
```

This file is the authoritative input for Stage 3 fan-out **and is local to this migration run only**. Do NOT advance to Stage 3 until written.

**⚠️ Registry write policy**: This file MUST NOT be merged into `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`. Per-subgraph ownership defined here is treated *as if* it were a registry entry for the duration of this run (so cross-subgraph references resolve correctly), but the global registry is the source of truth for cross-repo entities and is updated only through the platform's registry change process — never by this pipeline.

**Output consumed by**: Stages 3, 4, 5, 6, 8 (per-subgraph fan-out); Stages 7, 9 (aggregate over all subgraphs)

### Stage 3: Schema Generation

Read `{out_dir}/SUBGRAPH-TOPOLOGY-DECISION.json` written by Stage 2.5.

**If `topology = monolith`** (one entry in `subgraphs[]`): spawn the agent ONCE, output to `{out_dir}/`.

**If `topology = split`** (N entries in `subgraphs[]`): spawn the agent N times sequentially — once per subgraph — each scoped to that subgraph's entities and endpoint paths, with output to `{out_dir}/subgraphs/<name>/`. Schemas in different subgraphs MUST NOT redefine the same `OWN` entity; cross-subgraph references use `@key`-only stubs (REFERENCE relationship).

Agent invocation (apply per subgraph, substituting `{subgraph_name}`, `{owned_entities}`, `{endpoint_paths_glob}`, `{subgraph_out_dir}`):

```
Agent({
  subagent_type: "sephora-gql-schema-generator",
  prompt: "Generate GraphQL schema from analysis results. SKILL_ROOT={skill_root}. Output dir: {subgraph_out_dir}. SUBGRAPH SCOPE: name='{subgraph_name}', owned_entities={owned_entities}, endpoint_paths_glob={endpoint_paths_glob}. ONLY include endpoints/types matching this scope; treat entities owned by sibling subgraphs in the same repo as REFERENCE (@key stub only). Load context/federation-rules.md, context/schema-standards.md, context/framework-layouts.md. Apply all 26 schema design rules. Run entity extension analysis with anti-hallucination protocol. Generate traceability matrix. Write schema.graphql BEFORE returning."
})
```

For monolith, omit the `SUBGRAPH SCOPE:` clause (or pass `name='{repo-name}', owned_entities=<all>, endpoint_paths_glob=['**/*']`).

**⏸ HUMAN REVIEW GATE — Stage 3** (BLOCKING — highest-leverage review in the pipeline)

After agent returns, present this summary to the user:
- Path to generated `schema.graphql`
- Counts: types / fields / queries / mutations / subscriptions
- Federation directives used (`@key`, `@shareable`, `@provides`, `@requires`, `@override`, `@inaccessible`, `@tag`)
- Entity extensions added (which entities this subgraph extends, and which fields)
- Deprecations introduced (with replacement guidance)
- Traceability matrix coverage % (REST endpoint → GraphQL field mapping)
- Any anti-hallucination warnings the agent flagged

Then call `AskUserQuestion`:
- header: `"Schema review"`
- question: `"Approve generated schema and proceed to validation?"`
- options: `"Approve"` (Recommended) | `"Reject — provide feedback"`

On Reject: re-spawn `sephora-gql-schema-generator` with the original prompt PLUS:
`ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <feedback>`
Repeat the gate. Do NOT advance to Stage 4 until approved.

**Output consumed by**: Stage 4 (schema.graphql)

### Per-subgraph fan-out for Stages 4, 5, 6, 8

For every stage in {4, 5, 6, 8}, read `{out_dir}/SUBGRAPH-TOPOLOGY-DECISION.json` and iterate over `subgraphs[]`:

- **`topology = monolith`** (single entry): spawn the stage's agent ONCE with the original `{out_dir}` and `{schema_path}` paths.
- **`topology = split`** (N entries): spawn the stage's agent N times **sequentially**, one per subgraph. Substitute these per-iteration variables before invocation:
  - `{subgraph_name}` ← `subgraphs[i].name`
  - `{subgraph_out_dir}` ← `{out_dir}/subgraphs/{subgraph_name}/`
  - `{subgraph_schema_path}` ← `{subgraph_out_dir}/schema.graphql`
  - `{subgraph_impl_dir}` ← `{subgraph_out_dir}/implementation/`
  - `{service_name}` ← `{repo-name}-{subgraph_name}`

  Append to the prompt: `SUBGRAPH SCOPE: name='{subgraph_name}', topology=split, sibling_subgraphs=[<other subgraph names>]. Treat sibling subgraphs as REFERENCE-only (in-run ownership only — DO NOT mutate ~/.claude/agents/_reference/_shared/graphql/entity-registry.json).`

  **Gate semantics under split**: a stage gate (Stage 4 GATE, Stage 8 review) must PASS for ALL subgraphs before the pipeline advances. ANY subgraph FAIL halts the pipeline; the gate's retry/feedback loop re-runs the failing subgraph(s) only.

Stages 7 (Migration Planning) and 9 (Quality Gate) do **not** fan out — they aggregate across all subgraphs in a single invocation (see those stages for their split-aware prompts).

The agent prompts below are written for the monolith case. Apply the substitutions above when iterating per subgraph.

### Stage 4: Schema Validation [GATE]

Spawn agent: `sephora-gql-schema-validator` (per-subgraph fan-out per the rules above)

```
Agent({
  subagent_type: "sephora-gql-schema-validator",
  prompt: "Validate schema at '{schema_path}'. SKILL_ROOT={skill_root}. Service name: {service_name}. Run 16 validation rules, auto-fix high-confidence issues, run composition validation with rover. Retry up to 3 times on composition failure. Return quality score and validation status."
})
```

**Composition under split**: each subgraph is validated independently, then the orchestrator runs ONE final `rover supergraph compose` over all N subgraph schemas together to verify they compose as a coherent supergraph slice. A composition failure here halts the pipeline (no auto-retry — usually indicates a topology mistake).

**Gate logic**: If status is FAIL after 3 retries, STOP pipeline. Report failures to user. Do NOT proceed to Stage 5.

**👁 CHECKPOINT — Stage 4 (auto-fix diff)**

After the automated GATE passes, print a one-paragraph summary inline:
- Composition status (PASS / PASS-WITH-WARNINGS)
- Quality score
- Auto-fixes applied (rule → before → after) — list each transformation the validator made on the human-approved schema so the architect can see it

Proceed to Stage 5 without prompting. (User can interrupt if any auto-fix is unacceptable.)

**Output consumed by**: Stage 5 (validated schema)

### Stage 5: Code Generation

Spawn agent: `sephora-gql-code-generator` (per-subgraph fan-out)

```
Agent({
  subagent_type: "sephora-gql-code-generator",
  prompt: "Generate implementation code for validated schema at '{schema_path}'. SKILL_ROOT={skill_root}. Output dir: {out_dir}/implementation/. Detect framework, generate resolvers, DataLoaders, error formatting, federation tracing. Re-read schema and entity registry before generating code."
})
```

**Output consumed by**: Stage 6 (implementation code)

### Stage 6: Test Generation

Spawn agent: `sephora-gql-test-generator` (per-subgraph fan-out)

```
Agent({
  subagent_type: "sephora-gql-test-generator",
  prompt: "Generate test suites for schema at '{schema_path}' and implementation at '{impl_dir}'. SKILL_ROOT={skill_root}. Generate federation tests (6 categories), performance tests (k6/Artillery), executable tests (5 categories). Auto-detect framework. Configure CI/CD and coverage thresholds."
})
```

**Output consumed by**: Stage 7 (test infrastructure)

### Stage 7: Migration Planning

**Aggregate stage — does NOT fan out.** Spawn agent ONCE with the topology decision and all per-subgraph artifacts as input, even when `topology = split`. The migration plan is repo-wide and must show the cross-subgraph rollout sequence.

Spawn agent: `sephora-gql-migration-planner`

```
Agent({
  subagent_type: "sephora-gql-migration-planner",
  prompt: "Generate migration planning artifacts. SKILL_ROOT={skill_root}. Output dir: {out_dir}. Read output-manifest.md for file list. TOPOLOGY: read {out_dir}/SUBGRAPH-TOPOLOGY-DECISION.json -- if topology=split, produce ONE cross-subgraph roadmap covering all N subgraphs (per-subgraph schemas at {out_dir}/subgraphs/<name>/schema.graphql), with explicit migration ordering, inter-subgraph deprecation coordination, and per-consumer client impact (which clients hit which subgraph). Generate REST-to-GraphQL mapping, client impact analysis, deprecation plan, fragment patterns."
})
```

**⏸ HUMAN REVIEW GATE — Stage 7** (BLOCKING — cross-team coordination)

After agent returns, present this summary to the user:
- Roadmap phases & duration (Phase 1 / 2 / 3 with estimated weeks each)
- REST endpoints scheduled for deprecation (with `Sunset` dates)
- Client impact summary: which consuming repos / teams are affected, and the breaking-change count per consumer
- Deprecation plan highlights (any high-risk migrations)
- Fragment pattern recommendations for clients

Then call `AskUserQuestion`:
- header: `"Migration plan"`
- question: `"Approve migration roadmap and deprecation plan?"`
- options: `"Approve"` (Recommended) | `"Reject — provide feedback"`

On Reject: re-spawn `sephora-gql-migration-planner` with the original prompt PLUS:
`ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <feedback>`
Repeat the gate. Do NOT advance to Stage 8 until approved.

**Output consumed by**: Stage 8 (planning artifacts)

### Stage 8: Security & Cost Analysis

Spawn agent: `sephora-gql-security-analyzer` (per-subgraph fan-out)

```
Agent({
  subagent_type: "sephora-gql-security-analyzer",
  prompt: "Analyze schema at '{schema_path}' for security and performance. Service: {service_name}. SKILL_ROOT={skill_root}. Part 1: PII detection, CCPA compliance, PCI-DSS, authorization recommendations. Part 2: Query complexity, N+1 detection, DataLoader implementations, caching strategy. Write reports to {out_dir}."
})
```

**Gate under split**: present per-subgraph findings grouped by subgraph. Approve advances ALL subgraphs; Reject loops only the subgraph(s) the reviewer flags.

**⏸ HUMAN REVIEW GATE — Stage 8** (BLOCKING — compliance signoff)

After agent returns, present this summary to the user:
- PII fields detected (with field path + recommended `@tag(name: "pii")` placement)
- CCPA findings (any consumer-rights gaps)
- PCI-DSS findings (any payment data exposure)
- Authorization recommendations (which fields/types need `@authenticated` / `@requiresScopes`)
- Query complexity score + recommended max-depth / max-cost limits
- N+1 risks identified + DataLoader implementations proposed

Then call `AskUserQuestion`:
- header: `"Security review"`
- question: `"Approve security & cost analysis findings?"`
- options: `"Approve"` (Recommended) | `"Reject — provide feedback"`

On Reject: re-spawn `sephora-gql-security-analyzer` with the original prompt PLUS:
`ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <feedback>`
Repeat the gate. Do NOT advance to Stage 9 until approved.

**Output consumed by**: Stage 9 (security/perf reports)

### Stage 9: Quality Gate [GATE]

**Aggregate stage — does NOT fan out.** Spawn agent ONCE; under `topology = split` it audits ALL subgraphs in a single invocation and produces one cross-subgraph delivery summary.

Spawn agent: `sephora-gql-quality-gate`

```
Agent({
  subagent_type: "sephora-gql-quality-gate",
  prompt: "Execute final quality gate on migration at '{out_dir}'. SKILL_ROOT={skill_root}. Schema: {schema_path}. TOPOLOGY: read {out_dir}/SUBGRAPH-TOPOLOGY-DECISION.json -- if topology=split, run the 11-item checklist and self-correction audit against EACH per-subgraph schema at {out_dir}/subgraphs/<name>/schema.graphql, then emit one consolidated pass/fail summary (one row per subgraph + overall). Phase 1: 11-item validation checklist + standard component proposals. Phase 2: Self-correction audit from self-correction-audit-checklist.md. Do NOT pass if any check fails on any subgraph. Fix and re-verify."
})
```

**Gate logic**: If status is FAIL, report failures. Agent will attempt self-correction (fix and re-audit). If still FAIL after correction, STOP and report to user.

**👁 CHECKPOINT — Stage 9 (pre-delivery)**

After the automated GATE passes, print a one-paragraph summary inline:
- Pass/fail per checklist item (11-item validation + standard component proposals)
- Self-correction audit result (any items the agent fixed during the audit)
- Final delivery package: schema path, code dir, test dir, planning artifacts, security reports

Proceed to Delivery without prompting.

### Delivery

After Stage 9 passes, report to user:
1. Summary of generated migration package
2. Location of output directory
3. Key findings (entity ownership, standard component proposals, security issues)
4. Next steps (review schema, run tests, deploy to staging)

---

## Context Files

These files are loaded on demand by agents (via `$SKILL_ROOT`):

| File | Used By Agent | Purpose |
|------|---------------|---------|
| `context/federation-rules.md` | schema-generator | Federation 2 syntax, entity patterns, anti-patterns |
| `context/schema-standards.md` | schema-generator, code-generator | 26 schema design rules, error formatting, DGS requirements |
| `context/framework-layouts.md` | schema-generator, code-generator | Framework detection, file paths, implementation structure |
| `context/output-manifest.md` | migration-planner | Complete list of output files and directory structure |
| `context/self-correction-audit-checklist.md` | quality-gate | Final self-correction and quality gate checks |
| `context/pipeline-state-schema.md` | orchestrator (this SKILL.md) | Authoritative schema for `pipeline-state.json` — auto-resume + pause-and-resume |

## Graph Context (Shared Runtime Data)

Governance lives in `sephora-enterprise-context` and is synced to `~/.claude/agents/_reference/_shared/graphql/` by that repo's session-start hook:
- `entity-registry.json` — Authoritative entity ownership data
- `standards/standard-components.md` — Sephora Enterprise enums/scalars
- `standards/error-formatting.md`, `standards/authorization-policies.md`, `standards/subgraph-header-propagation.md`, `standards/service-error-contract.md`
- `federation-rules.md`, `schema-standards.md`, `enhanced-validation-rules.md`, `schema-design-learnings.md`, `entity-registry.md`

The live supergraph SDL is a per-skill runtime cache (refreshed via `rover supergraph fetch`):
- `$SKILL_ROOT/.cache/supergraph-schema.graphql` — Latest supergraph from GraphOS

## Standalone Commands (Legacy)

The `commands/graphql/` directory contains standalone slash commands that predate the agent architecture. They remain available for standalone invocation but their logic is now incorporated into the pipeline agents:

| Command | Now Part Of |
|---------|-------------|
| `/graphql:sync-graph-context` | sephora-gql-repo-discovery |
| `/graphql:migration-graphql-detection` | sephora-gql-codebase-analyzer |
| `/graphql:migration-openapi-detection` | sephora-gql-codebase-analyzer |
| `/graphql:migration-full-code-analysis` | sephora-gql-codebase-analyzer |
| `/graphql:detect-scalar-enum-opportunities` | sephora-gql-codebase-analyzer |
| `/graphql:validate-schema` | sephora-gql-schema-validator |
| `/graphql:validate-composition` | sephora-gql-schema-validator |
| `/graphql:generate-federation-tests` | sephora-gql-test-generator |
| `/graphql:generate-performance-tests` | sephora-gql-test-generator |
| `/graphql:generate-executable-tests` | sephora-gql-test-generator |
| `/graphql:generate-security-validation` | sephora-gql-security-analyzer |
| `/graphql:generate-cost-performance-analysis` | sephora-gql-security-analyzer |
| `/graphql:generate-final-validation` | sephora-gql-quality-gate |