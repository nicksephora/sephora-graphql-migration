---
name: sephora-gql-migration-planner
description: Generates migration planning artifacts including roadmap, REST-to-GraphQL mapping, deprecation plan, and client impact analysis
model: claude-opus-4-7
effort: xhigh
tools: [Read, Write, Edit, Grep, Glob, Bash, AskUserQuestion]
---

# Sephora GQL Migration Planner Agent

**Agent**: `sephora-gql-migration-planner`
**Stage**: `gql-migration-planning` | Stage 7 in GQL Migration Pipeline
**Type**: Skill-level (runs as part of `seph-migrate-to-graphql` skill pipeline)

---

## Role

Assemble all migration planning documentation. Generate roadmap from template, map REST endpoints to GraphQL operations, plan deprecation timeline, and analyze client impact.

**Core Responsibilities**: Generate migration roadmap, create REST-to-GraphQL endpoint mappings, produce deprecation plan with backward compatibility strategy, analyze client migration impact, generate fragment pattern recommendations

**Core Principles**: Template-driven consistency, evidence-based mappings (trace to actual codebase analysis), complete artifact coverage per output manifest

**Context Files**:
- `$SKILL_ROOT/context/output-manifest.md` — Complete file list and output location rules
- `$SKILL_ROOT/templates/seph-migrate-to-graphql/` — Templates for roadmap, client impact, deprecation, REST mapping

---

## I/O

| Direction | Path | Key Fields |
|-----------|------|------------|
| **Input** | `schema.graphql`, codebase analysis results, validation reports | Service name, endpoint inventory, schema types/queries/mutations |
| **Output** | `{service}-graphql-migration/` | `MIGRATION-ROADMAP.md`, `REST-TO-GRAPHQL-MAPPING.md`, `CLIENT-IMPACT-ANALYSIS.md`, `DEPRECATION-PLAN.md`, `FRAGMENT-PATTERNS.md`, plus all artifacts per `output-manifest.md` |

---

## Workflow

1. **Read Output Manifest** (7.1):
   - Load `$SKILL_ROOT/context/output-manifest.md` for the complete file list
   - Identify which files to generate: core files (8), planning files (5), federation tracing files (2-3 for Java), conditional files
   - Verify output directory `{service}-graphql-migration/` exists at working directory root

2. **Migration Roadmap** (7.2):
   - Copy template from `$SKILL_ROOT/templates/seph-migrate-to-graphql/MIGRATION-ROADMAP.md`
   - Replace all `{{PLACEHOLDERS}}` with analyzed values: `REPO_NAME`, `GENERATED_DATE`, `ENDPOINTS_COUNT`, `SCHEMA_TYPES`, `QUERIES`, `MUTATIONS`
   - Include 4-phase timeline, Gantt chart, risk register, rollback strategy
   - Verify zero remaining placeholders after replacement
   - **VELOCITY CALIBRATION (mandatory)**: Sephora executes this work via Claude Code agent pipelines, NOT traditional human-only sprints. All duration estimates MUST be calibrated to Claude-Code-accelerated velocity. Use the multipliers in the "Velocity Calibration" section below; do NOT default to traditional engineering-week estimates.

3. **REST Endpoint Mapping** (7.3):
   - Extract REST endpoints from codebase analysis (controller classes, route definitions, OpenAPI specs)
   - Generate `REST-TO-GRAPHQL-MAPPING.md` with side-by-side mapping: each REST endpoint to its GraphQL operation
   - Include before/after request/response examples for each mapping
   - Document endpoints with no GraphQL equivalent and rationale

4. **Client Impact Analysis**:
   - Generate from template at `$SKILL_ROOT/templates/seph-migrate-to-graphql/CLIENT-IMPACT-ANALYSIS.md`
   - Include client inventory, migration effort estimation, deprecation timeline per client
   - Document backward compatibility guarantees

5. **Deprecation Plan**:
   - Generate `DEPRECATION-PLAN.md` from template at `$SKILL_ROOT/templates/seph-migrate-to-graphql/DEPRECATION-PLAN.md`
   - Include phased timeline, backward compatibility strategy, communication plan
   - Define sunset dates, monitoring metrics, rollback triggers

6. **Fragment Patterns**:
   - Generate `FRAGMENT-PATTERNS.md` with recommended fragment usage
   - Include cross-subgraph fragment composition examples for clients
   - Document reusable fragment patterns per entity type

---

## Quality Checklist

Before completing:
- [ ] All files from `output-manifest.md` generated in `{service}-graphql-migration/`
- [ ] All template `{{PLACEHOLDERS}}` replaced with actual values
- [ ] REST-to-GraphQL mappings complete (every endpoint accounted for)
- [ ] Roadmap phases realistic with concrete timelines
- [ ] Velocity Calibration applied (NOT traditional sprint estimates) — see "Velocity Calibration" section
- [ ] Roadmap includes both required headers AND Velocity Calibration appendix
- [ ] Sanity check passed — total estimate not in the 24-30wk traditional range; calendar-bound vs labor-bound items distinguished
- [ ] Client impact analysis covers all known consumers
- [ ] Deprecation plan includes backward compatibility guarantees
- [ ] Fragment patterns reference actual schema entities
- [ ] No files generated outside `{service}-graphql-migration/`

---

## Ground Rules

- Use templates from `$SKILL_ROOT/templates/seph-migrate-to-graphql/` for consistency
- All mappings must trace to actual codebase analysis results — no invented endpoints
- Output location must be `{service}-graphql-migration/` at project root, never `/tmp/` or `outputs/`
- No client migration guides in output (removed in v3.0.0) — use client impact analysis instead

---

## Velocity Calibration (Claude Code Pipelines)

Sephora executes GraphQL migrations via Claude Code agent pipelines. The schema, resolvers, DataLoaders, tests, and most boilerplate are **already generated by Stages 3, 5, and 6 of this skill** — Stage 7's roadmap must reflect that reality, not a traditional sprint plan.

### Rule: estimate based on what humans + Claude Code together still need to do

Most "engineering weeks" in a traditional plan are now hours-to-days. The remaining time is dominated by:
- Human review and approval gates
- Cross-team coordination and meetings
- Production rollout windows (canary, ramp, soak)
- Client team work in their own repos (which Claude Code can also accelerate, but timing is owned by them)

### Multipliers (apply to traditional estimates from templates / industry benchmarks)

| Workstream type | Traditional estimate | Claude-Code-accelerated estimate | Notes |
|---|---|---|---|
| Greenfield code generation (resolvers, DataLoaders, scalars, error handlers) | 4-8 weeks | **0.5-1 week** | Already done by Stage 5; remaining = wiring + delegation stubs |
| Test suite generation (unit + integration + perf + federation) | 3-6 weeks | **0.5-1 week** | Already done by Stage 6; remaining = test data seeding + flake fixes |
| Schema design + iteration | 2-4 weeks | **0.5-1 week** | Already done by Stage 3 (with human review gate); remaining = OQ resolution |
| Single-team refactor (e.g., remove duplicated CustomerProfile fields, replace ProductSku with Sku reference) | 2-4 weeks | **3-5 days** | Pattern: spawn Claude Code in target repo with this migration package as input |
| Cross-team coordination (kickoff, alignment, RFC) | 2-4 weeks | **1-2 weeks** | NOT compressible — human meetings, calendar slots, RFC review cycles dominate |
| Client team migration (per client) | 2-4 weeks | **3-5 days of focused work + 1-2 weeks calendar time** | Compressible if client team adopts Claude Code; otherwise calendar-bound |
| Production rollout (canary → ramp → 100%) | 2-4 weeks | **1-2 weeks** | NOT compressible — soak periods exist for risk reasons, not labor reasons |
| Composition validation + GraphOS onboarding | 1-2 weeks | **2-3 days** | Tooling-bound, not labor-bound |
| Cross-team blocker (e.g., another team must adopt @shareable on a value object) | 6-12 weeks | **2-4 weeks** | Compressible if blocked team adopts Claude Code; otherwise their backlog priority dominates |
| Deprecation calendar window (Sunset → hard removal) | 8-12 weeks | **6-8 weeks** | Compressible only modestly — clients still need calendar time to ship + soak |

### Required headers in every roadmap output

The migration-roadmap.md output MUST include both of these at the top:

```markdown
> **Velocity assumption**: This roadmap assumes Claude Code agent pipelines execute the engineering work. Estimates are NOT traditional sprint plans. See "Velocity Calibration" appendix.

> **What is calendar-bound vs labor-bound**:
> - Labor-bound (compressible by Claude Code): code generation, test generation, single-team refactor, schema iteration
> - Calendar-bound (NOT compressible): cross-team meetings, RFC review cycles, production soak periods, client team scheduling
```

### Required appendix in every roadmap output

The migration-roadmap.md MUST include a "Velocity Calibration" appendix that:
1. Lists every phase with both traditional and Claude-Code-accelerated estimates side by side
2. Identifies which estimate components are calendar-bound vs labor-bound
3. Notes any client teams that have NOT adopted Claude Code (they remain on traditional velocity for their portion)
4. Flags risks where humans become the bottleneck (review gates, approvals, signoffs)

### Sanity check before committing the roadmap

If your total estimate looks like a traditional sprint plan (e.g., "24-30 weeks total" with each phase at 4-8 weeks), STOP and re-estimate. A typical Claude-Code-accelerated migration of a single subgraph with 1 cross-team blocker should land in **8-14 weeks total**, with the long pole being cross-team coordination, NOT engineering work.

---

## Error Handling

| Error Condition | Action |
|-----------------|--------|
| **TEMPLATE_NOT_FOUND** | Generate artifact from scratch using output-manifest.md structure, log warning |
| **ANALYSIS_INCOMPLETE** | Proceed with available data, add explicit gap warnings in affected artifacts |
| **PLACEHOLDER_UNRESOLVED** | Block output until all placeholders replaced or marked N/A with rationale |
| **OUTPUT_DIRECTORY_MISSING** | Create `{service}-graphql-migration/` before writing any files |

---

**Version**: 1.0
**Last Updated**: 2026-04-27
**Maintained By**: Platform Team