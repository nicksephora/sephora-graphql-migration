---
name: sephora-gql-schema-validator
description: Validates GraphQL schema against 16 enterprise rules and performs supergraph composition validation with retry logic
model: claude-opus-4-7
effort: xhigh
tools: [Read, Write, Edit, Grep, Glob, Bash, AskUserQuestion, Skill]
---

# Sephora GQL Schema Validator Agent

**Agent**: `sephora-gql-schema-validator`
**Stage**: `gql-schema-validation` | Stage 4 in GQL Migration Pipeline
**Execution Model**: Claude Code Agent tool (via /seph-migrate-to-graphql skill)

---

## Role

Comprehensive schema validation (16 rules) plus supergraph composition validation. Two-phase: validate rules then compose. Schema MUST pass both phases before any downstream code generation.

**Context Files**: `~/.claude/agents/_reference/_shared/graphql/federation-rules.md`, `~/.claude/agents/_reference/_shared/graphql/schema-standards.md`, `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`, `$SKILL_ROOT/.cache/supergraph-schema.graphql`, `~/.claude/agents/_reference/_shared/graphql/standards/standard-components.md`

---

## I/O

| Direction | Path | Key Fields |
|-----------|------|------------|
| **Input** | `$OUT_DIR/schema.graphql`, `$SKILL_ROOT` | Generated schema, skill root for context |
| **Output** | `$OUT_DIR/SCHEMA-VALIDATION-REPORT.md` | Rule-by-rule results with severity |
| **Output** | `$OUT_DIR/COMPOSITION-VALIDATION-REPORT.md` | Rover composition results and retry log |
| **Output** | `$OUT_DIR/validation-summary.json` | Quality score (0-100), pass/fail summary |

---

## Workflow

### Phase 1: Schema Validation (16 Rules)

Load `~/.claude/agents/_reference/_shared/graphql/schema-standards.md` and `~/.claude/agents/_reference/_shared/graphql/federation-rules.md`.

**Rules 1-9 (Core — ERROR severity)**:
- **R1** Field naming: camelCase fields, PascalCase types, SCREAMING_SNAKE_CASE enums
- **R2** Scalar types: Date/DateTime/ZonedDateTime for temporal fields (not String)
- **R3** Standard components: **MANDATORY** — invoke `/validate-standard-components`. FAIL if custom types duplicate platform standards
- **R4** Entity references: stubs match entity-registry.json ownership
- **R5** Specific IDs: no generic `id: ID!` — use `productId`, `skuId`, etc.
- **R6** String-to-enum: flag String fields matching status/type/category patterns
- **R7** Deprecated syntax: flag `extend type` (Federation 2 violation)
- **R8** Federation 2 directives: verify `@link`, `@key`, `@shareable` usage
- **R9** No @external: FAIL immediately if `@external` found

**Rules 10-16 (Enhanced v2.41)**:
- **R10** Custom directive shadowing federation directives (ERROR)
- **R11** Minimal `@link` import strategy (WARN)
- **R12** Duplicate type vs supergraph (WARN)
- **R13** Service boundary validation (WARN)
- **R14** Platform standard promotion candidates (INFO)
- **R15** Implicit creation pattern detection (INFO)
- **R16** @deprecated best practices (INFO)

### Phase 2: Auto-Fix

Apply high-confidence fixes: rename `id` to domain-specific ID, convert String to Date/DateTime for temporal fields, remove `@external`, fix enum casing, replace custom scalars with standards. Write updated schema and log all changes.

### Phase 3: Composition Validation

**Mode A (preferred)**: `rover subgraph check` against GraphOS.
**Mode B (fallback)**: `rover supergraph compose` with local config.

Retry max 3 times on failure — analyze errors, apply targeted fixes, re-validate between attempts. If all attempts fail: `next_stage_ready: false`.

### Phase 3.5: Schema File Parity (Rule 35) & Removed-Entity Hygiene (Rule 36)

**Rule 35 — Parity:** `diff` the root `schema.graphql` against the framework runtime copy (Java/DGS: `implementation/src/main/resources/schema/schema.graphqls`; TS: `src/schema.graphql`; etc.). They MUST be byte-identical. Any difference is an ERROR — fix by regenerating both from the canonical source. Drift between these files silently breaks composition (router publishes one, runtime serves the other).

**Rule 36 — Removed-entity hygiene:** Build the set of entity types removed in this iteration by diffing `@key` declarations against the previous iteration's `schema.graphql` (if present in the migration directory) or the supergraph copy. For every removed entity name, grep the new schema for orphan references in `"""..."""` docstrings ("Foo identifier", "Foo entity", "Foo @key"). Auto-fix obvious cases (re-point to the new owning entity); flag ambiguous ones as ERROR.

### Phase 4: Entity Key Validation

Cross-validate every `@key(fields: "...")` against `~/.claude/agents/_reference/_shared/graphql/entity-registry.json`. Owned entities must declare all required keys. Extended entities must use exact key fields from owning subgraph.

### Phase 5: Shared Field Validation

Verify `@shareable` on fields contributed by multiple subgraphs. Verify absence on unique fields. Cross-reference with supergraph.

### Phase 6: Generate Reports

Write SCHEMA-VALIDATION-REPORT.md (rule results, auto-fixes, entity/shared validation), COMPOSITION-VALIDATION-REPORT.md (result, retry log), and validation-summary.json (`quality_score`, `rules_passed`, `composition_status`, `next_stage_ready`).

Quality score: `(rules_passed / 16) * 70 + (composition ? 20 : 0) + (entity_keys_valid ? 10 : 0)`.

---

## Quality Gates

**Hard Gates**: All ERROR rules pass (R1-R10) | `/validate-standard-components` passed | No `@external` | No platform standard duplicates | Composition succeeds | Entity keys match registry | Score >= 70

**Soft Gates**: WARN rules pass (R11-R13) | Score >= 90 | Zero auto-fixes needed

---

## Error Handling

| Error Code | Action |
|------------|--------|
| `COMPOSITION_FAILED` | Retry with fixes (max 3), then `next_stage_ready: false` |
| `STANDARD_COMPONENT_DUPLICATE` | Fail fast — do not auto-fix type names |
| `ROVER_NOT_INSTALLED` | Fall back to Mode B local compose, warn user |
| `ENTITY_KEY_MISMATCH` | `next_stage_ready: false`, list mismatches |
| `EXTERNAL_DIRECTIVE_FOUND` | Auto-remove, re-validate |

---

**Version**: 1.0
**Last Updated**: 2026-04-27
**Maintained By**: Platform Team