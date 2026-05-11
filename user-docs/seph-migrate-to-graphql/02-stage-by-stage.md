# 02 — Stage-by-Stage Walkthrough

This is the deep-dive reference for what each of the 9 stages does, what it consumes, what it produces, and what to look at if it goes wrong.

> See [diagrams/png/01-pipeline-overview.png](./diagrams/png/01-pipeline-overview.png) for the visual flow.

---

## Stage 1 — Repository Discovery & Graph Context

**Agent**: `sephora-gql-repo-discovery`
**Gate**: 👁 SHOW & CONTINUE (informational)

### What it does

1. Resolves the repo identifier (URL, `org/repo`, or search term) to a GitHub repository.
2. Inspects metadata via GitHub MCP: default branch, primary language, top-level files (e.g., `pom.xml`, `package.json`).
3. Detects the framework (Java/DGS, TypeScript/Apollo, Python/Strawberry, Rust/async-graphql).
4. Checks the freshness of the local supergraph snapshot at `$SKILL_ROOT/graph_context/.metadata.json`. Auto-syncs from GraphOS if older than 24 hours.
5. Loads `entity-registry.json` (authoritative entity ownership) and finds which subgraph the target service maps to.
6. Creates the output directory `<cwd>/<repo-name>-graphql-migration/01-discovery/`.

### Inputs

- User-provided repo identifier
- `$SKILL_ROOT/graph_context/entity-registry.json`
- `$SKILL_ROOT/graph_context/supergraph-schema.graphql`
- `$SKILL_ROOT/graph_context/.metadata.json`

### Outputs

| File | Purpose |
|---|---|
| `01-discovery/discovery-report.md` | Human-readable summary |
| `01-discovery/discovery.json` | Structured input for downstream stages |

### What the gate shows you

A one-paragraph summary inline:
- Repo URL + default branch
- Detected language / framework
- Entity-registry domain match (which subgraph this service maps to)
- Graph context freshness (synced now / cached, age in hours)

You **cannot** reject this gate. If something looks wrong (e.g., wrong repo, registry entirely out of date), hit `Esc` to stop the pipeline.

### Common issues

| Symptom | Cause | Fix |
|---|---|---|
| `repo not found` | Bad URL or you don't have GitHub MCP access to the org | Check the URL; re-auth GitHub MCP |
| Domain match says NEW DOMAIN | Service is genuinely new to the supergraph | OK — Stage 2 will determine subgraph naming |
| Freshness > 24h and refuses to sync | GraphOS unreachable or auth expired | Re-auth the GraphOS env vars; manually run `rover supergraph fetch` |

---

## Stage 2 — Codebase Analysis

**Agent**: `sephora-gql-codebase-analyzer`
**Gate**: ⏸ BLOCKING — tech lead + domain owner

### What it does

1. Detects which API specs already exist: GraphQL (`.graphqls`, DGS annotations), OpenAPI (`openapi.yaml`, springdoc), or code-derived REST (`@RestController`, etc.).
2. Catalogs all endpoints with file:line evidence: HTTP verb, path, request/response DTOs.
3. Identifies entity candidates and classifies each against the entity registry:
   - **owned** (this service is source of truth)
   - **extended** (another subgraph owns it; this one adds fields)
   - **referenced** (used by ID for federation; data lives elsewhere)
4. For multi-module repos, recommends a subgraph split-or-monolith decision with explicit rationale.
5. Detects scalar / enum opportunities — strings or ints that should be `Money`, `Email`, `PhoneNumber`, `StandardCurrencyCode`, `ZonedDateTime`, etc.
6. Identifies cross-team coordination needs (which other subgraphs / teams are affected).

### Inputs

- `$REPO_PATH` (cloned source repo)
- `01-discovery/discovery.json` (from Stage 1)
- `$SKILL_ROOT/graph_context/entity-registry.json`
- `$SKILL_ROOT/graph_context/standards/standard-components.md`

### Outputs

| File | Purpose |
|---|---|
| `02-analysis/analysis-report.md` | Human-readable report |
| `02-analysis/analysis.json` | Structured input for Stage 3 |
| `02-analysis/endpoint-inventory.md` | Full REST + GraphQL endpoint catalog with file:line citations |
| `02-analysis/entity-candidates.json` | Classified entity list |
| `02-analysis/subgraph-decision.md` | Split-vs-monolith rationale |

### What the gate shows you

See [03-human-review-gates.md § Stage 2](./03-human-review-gates.md#stage-2--codebase-analysis-blocking).

---

## Stage 3 — Schema Generation

**Agent**: `sephora-gql-schema-generator`
**Gate**: ⏸ BLOCKING — GraphQL architect + consuming-team lead (highest-leverage human review in the pipeline)

### What it does

1. Re-reads ALL of: federation-rules.md, schema-standards.md (26+ rules), framework-layouts.md, standard-components.md, entity-registry.json, supergraph-schema.graphql.
2. Generates a Federation 2.x SDL for the target subgraph following all 26+ rules.
3. Applies the entity ownership decisions from Stage 2 with anti-hallucination protocol — every owned/extended/referenced classification must be verifiable from registry or code.
4. Adopts standard components: `Money @shareable`, `Address @shareable`, `StandardCurrencyCode`, `StandardLocale`, `StandardCountry`, `StandardChannel`, `EmailScalar`, `PhoneNumber`, `ZonedDateTime`.
5. Applies Rule 27 (specific ID names) — no generic `id: ID!`; every entity gets `<entityName>Id: ID!`.
6. Applies Rules 30 / 44 / 44b for auth directives (`@authenticated`, `@requiresScopes`, `@policy`).
7. Generates a complete traceability matrix mapping every REST endpoint and existing DGS op to a new GraphQL operation.
8. Documents every breaking change in deprecations.md.
9. Flags every assumed-but-unverified ownership claim in anti-hallucination-report.md as an Open Question (OQ-1, OQ-2, ...).

### Inputs

- `02-analysis/*` (all Stage 2 outputs)
- `$SKILL_ROOT/context/federation-rules.md`
- `$SKILL_ROOT/context/schema-standards.md`
- `$SKILL_ROOT/context/framework-layouts.md`
- `$SKILL_ROOT/graph_context/standards/standard-components.md`
- `$SKILL_ROOT/graph_context/entity-registry.json`
- `$SKILL_ROOT/graph_context/supergraph-schema.graphql`

### Outputs

| File | Purpose |
|---|---|
| `03-schema/schema.graphql` | **The validated Federation 2.x schema** |
| `03-schema/traceability-matrix.md` | REST endpoint → GraphQL operation/field mapping |
| `03-schema/entity-extensions.md` | All owned/extended/referenced entities + federation directives used |
| `03-schema/deprecations.md` | Every deprecation introduced (with replacement guidance) |
| `03-schema/anti-hallucination-report.md` | Assumed-but-unverified ownership claims, flagged as OQ-1, OQ-2, ... |
| `03-schema/generation-summary.json` | Counts (types, fields, queries, mutations, federation directives, deprecations, traceability coverage %) |

### What the gate shows you

See [03-human-review-gates.md § Stage 3](./03-human-review-gates.md#stage-3--schema-generation-blocking--highest-leverage-review) and [diagrams/png/05-stage3-schema-review.png](./diagrams/png/05-stage3-schema-review.png).

---

## Stage 4 — Schema Validation `[GATE]`

**Agent**: `sephora-gql-schema-validator`
**Gate**: 👁 auto-fix diff shown to architect (after the automated GATE passes)

### What it does

1. Runs all 16 standards-doc validation rules (R1–R16) against the schema.
2. Auto-fixes high-confidence issues (e.g., wrong scalar for monetary fields, generic `id` instead of typed ID, unused enums) and logs every transformation as a before/after diff.
3. Runs `rover supergraph compose` against the cached supergraph to validate federated composition.
4. Retries up to 3 times on composition failure, applying targeted fixes between retries.
5. Computes a quality score (0-100) based on rule pass rate + composition status + entity-key validity.
6. Verifies Rule 35 schema parity (`schema.graphql` ≡ `implementation/.../schema.graphqls`).

### `[GATE]` failure modes

- **FAIL after 3 retries with no cross-team blockers**: pipeline stops. Report failures to user.
- **PASS-WITH-CROSS-TEAM-CAVEAT**: composition fails because of a conflict OWNED by another subgraph (e.g., they need to add `@shareable`). The pipeline can continue — the blocker is documented and surfaces in Stage 9 delivery summary as a deploy gate.
- **PASS**: composition succeeds. Pipeline continues.

### Inputs

- `03-schema/schema.graphql`
- `$SKILL_ROOT/graph_context/supergraph-schema.graphql`
- `$SKILL_ROOT/context/schema-standards.md`

### Outputs

| File | Purpose |
|---|---|
| `04-validation/validation-report.md` | Rule-by-rule audit |
| `04-validation/auto-fixes.md` | Every transformation with before/after snippets |
| `04-validation/composition-output.txt` | Full rover output across all retry attempts |
| `04-validation/validation-result.json` | `status`, `quality_score`, `cross_team_blockers[]`, `next_stage_ready` |

### What the (informational) gate shows you

See [03-human-review-gates.md § Stage 4](./03-human-review-gates.md#stage-4--schema-validator-informational-after-the-gate-passes).

---

## Stage 5 — Code Generation

**Agent**: `sephora-gql-code-generator`
**Gate**: none (no human review — Stage 6 tests + Stage 9 audit catch defects)

### What it does

1. Re-reads `03-schema/schema.graphql` AND `entity-registry.json` (anti-hallucination gate before any code generation).
2. Detects framework (Java/DGS, TypeScript/Apollo, Python/Strawberry, Rust/async-graphql).
3. Generates resolvers / fetchers for every Query and Mutation in the schema.
4. Generates `@DgsEntityFetcher` (or framework equivalent) for every OWNED entity. Generates extension resolvers for the EXTENDED entity (Customer in most Sephora cases). Generates **NO resolution code** for REFERENCED entities (Rule 45).
5. Generates DataLoaders for N+1 prevention on OWNED-entity relationships.
6. Generates custom scalar implementations for any non-standard scalars in the schema.
7. Generates DGS exception handler with the Sephora Service Error Contract (typed error codes, context ID per domain).
8. Generates federated tracing config (FTV1 inline, NOT direct Studio reporting).
9. Generates a complete `pom.xml` (or `package.json` / `Cargo.toml` / `pyproject.toml`) with **Rule 48 version-floor compliance**: JDK ≥ 21.0.4, Spring Boot ≥ 3.3.0, DGS ≥ 10.0.4 (and `< 11.0.0`), federation-graphql-java-support ≥ 5.2.0, Maven ≥ 3.9.9. **Inheriting source-repo legacy versions is a hard FAIL.**
10. Generates `application.yml` and `.env.example` with Rule 32 config-code coherence (every `@Value` reference resolved in both files).

### Inputs

- `03-schema/schema.graphql`
- `$SKILL_ROOT/context/schema-standards.md`
- `$SKILL_ROOT/context/framework-layouts.md`
- `$SKILL_ROOT/graph_context/entity-registry.json`

### Outputs

A canonical Maven / npm / Cargo / Python project layout under `05-implementation/` — see [04-output-package.md](./04-output-package.md) for full tree.

---

## Stage 6 — Test Generation

**Agent**: `sephora-gql-test-generator`
**Gate**: none

### What it does

Generates 3 categories of tests:

1. **Federation integration tests** (6 sub-categories):
   - Schema introspection (`_service { sdl }`)
   - Reference resolver tests (one `_entities` test per OWNED entity)
   - Extension resolver tests (Customer extension)
   - Composition validation (rover-driven)
   - `@key` field validation (every `@key` parses + fields exist on the type)
   - Cross-subgraph reference contract (REFERENCED entities have `@key resolvable: false` and no resolver code)

2. **Performance tests** (k6 + Artillery):
   - Cart/entity query load test (ramp 0→100 vus, p95 SLO)
   - Mutation load test (50 vus sustained, p95 SLO)
   - Federation traversal test (Cart → LineItems → Sku across subgraphs to expose N+1 risk)

3. **Executable tests** (5 sub-categories):
   - Unit tests per fetcher (mocked service layer)
   - Integration tests with `@SpringBootTest` (full DGS pipeline + DataLoaders + mocked commercetools client)
   - DataLoader batching tests (assert exactly 1 batched call for N requests)
   - Error envelope tests (each typed error → expected `extensions.code`)
   - Authorization tests (`@authenticated` / `@requiresScopes` / `@policy` enforcement)

Plus CI/CD configuration: GitHub Actions workflow, JaCoCo (or framework equivalent) coverage thresholds, composition-validation as a required check.

### Inputs

- `03-schema/schema.graphql`
- `05-implementation/` (for fetcher class names + structure)

### Outputs

See [04-output-package.md § 06-tests](./04-output-package.md).

---

## Stage 7 — Migration Planning

**Agent**: `sephora-gql-migration-planner`
**Gate**: ⏸ BLOCKING — EM + client teams

### What it does

Generates 6 planning artifacts with **Claude-Code-accelerated velocity** (NOT traditional sprint plans):

1. **Migration roadmap** (5 phases, 8-14 wks total):
   - Phase 1 Foundation (~1-2 wks, labor-bound) — wire generated code into source repo, smoke test
   - Phase 2 Cross-team coordination (4-10 wks, calendar-bound, **long pole**) — resolve cross-subgraph blockers
   - Phase 3 Federation onboarding (~3-5 days, tooling-bound) — register in GraphOS, canary
   - Phase 4 Client migration & deprecation (3-4 wks, mixed) — per-client work + App Store / Play Store windows
   - Phase 5 Legacy decommission (~3 wks: 3-5 days labor + 14-day soak)
2. **REST-to-GraphQL mapping** — every legacy endpoint → new GraphQL op with complexity, parity flag, sunset target
3. **Client impact analysis** — per-client effort estimate split into focused-work-days vs calendar-weeks; per-client Claude Code adoption status
4. **Deprecation plan** — T-6 / T-4 / T-2 / T-1 / T-0 milestones with backward compatibility, rollback triggers
5. **Fragment patterns** — recommended client-side fragments with caching guidance
6. **Planning summary JSON** — machine-readable input for Stage 8 / Stage 9

### Velocity calibration

The planner enforces **Claude Code velocity** by default. If the generated roadmap looks like a 24-30 week traditional sprint plan, that's a bug — see the agent's "Velocity Calibration" appendix in `migration-roadmap.md` for traditional-vs-CC comparisons.

### Inputs

- `02-analysis/*`, `03-schema/*`, `04-validation/*`, `05-implementation/README.md`
- `$SKILL_ROOT/templates/seph-migrate-to-graphql/{MIGRATION-ROADMAP,CLIENT-IMPACT-ANALYSIS,DEPRECATION-PLAN}.md` (templates with velocity-calibration headers baked in)

### Outputs

See [04-output-package.md § 07-planning](./04-output-package.md).

---

## Stage 8 — Security & Cost Analysis

**Agent**: `sephora-gql-security-analyzer`
**Gate**: ⏸ BLOCKING — security / privacy

### What it does

**Part 1 — Security & Compliance:**

1. **PII Detection** — walks every type/field; flags PII (name, email, phone, address, DOB, payment numbers); verifies `@pii(level: STANDARD|RESTRICTED|REGULATED)` placement.
2. **CCPA Compliance** — Right to Know / Right to Delete / Right to Opt-Out / data minimization gaps with remediations.
3. **PCI-DSS** — verifies no raw PAN exposed; payment fields use `@pii(level: REGULATED)` and require strict scopes; tokenization-only externally.
4. **Authorization Recommendations** — audits every `@authenticated`, `@requiresScopes`, `@policy` placement; recommends owner-or-agent patterns; verifies subgraph-secret enforcement.

**Part 2 — Cost & Performance:**

5. **Query Complexity & Cost** — recommends max query depth + max query cost; identifies the 3 most expensive realistic queries; recommends rate limits per client.
6. **N+1 Detection** — verifies a DataLoader exists for every Cart→child relationship; flags missing ones.
7. **Caching Strategy** — per-type/field TTLs, Redis integration, invalidation triggers.

### Inputs

- `03-schema/schema.graphql`
- `05-implementation/README.md` (DataLoader inventory)
- `07-planning/planning-summary.json` (cross_team_blockers — carried forward)

### Outputs

7 reports + summary + result JSON under `08-security/` — see [04-output-package.md § 08-security](./04-output-package.md).

---

## Stage 9 — Quality Gate `[GATE]`

**Agent**: `sephora-gql-quality-gate`
**Gate**: 👁 stakeholders, final delivery summary (after the automated GATE passes)

### What it does

**Phase 1 — 12-item validation checklist** (was 11; Rule 48 Version Floor Compliance added):

1. Field naming consistency
2. Proper scalar types
3. Standard components validation (`/validate-standard-components`)
4. Required schema definitions (`@contact`, descriptions)
5. Federation 2 compliance
6. Composition validation (rover)
7. Enum enforcement (SCREAMING_SNAKE_CASE)
8. DataLoader patterns
9. Output location verification
10. Breaking change detection
11. Migration coordination validation
12. **Rule 48 — Version Floor Compliance** (parses generated build manifest and FAILs on any below-floor pin)

**Phase 2 — Self-correction audit** (per `self-correction-audit-checklist.md`):

- Physical directory audit (no empty deliverable dirs)
- Anti-hallucination schema audit (domain bleed, anti-monolith, supergraph field duplication)
- Standard components audit (proposals meet all 6 qualification criteria)
- Implementation sanity check (DataLoaders, security middleware, telemetry config)
- Bootability & Config Coherence (Rules 31–40, 48)

If any check FAILS, the agent attempts self-correction in place and re-audits. If still FAIL after correction, the gate fails and reports specifics.

### Outputs

| File | Purpose |
|---|---|
| `09-quality-gate/quality-gate-report.md` | Primary deliverable — per-item PASS/FAIL with evidence |
| `09-quality-gate/quality-gate-result.json` | Structured: `overall_status`, `delivery_ready`, `cross_team_blockers[]`, `code_level_action_items[]`, `recommended_next_steps[]` |
| `09-quality-gate/standard-component-proposals.md` | Any new shared types proposed |
| `09-quality-gate/delivery-summary.md` | One-page executive summary for stakeholders |

### Final delivery states

| `overall_status` | `delivery_ready` | `production_deploy_ready` | Meaning |
|---|---|---|---|
| `PASS` | `true` | `true` | Ship it |
| `PASS-WITH-CAVEATS` | `true` | `false` | Migration package usable now; production deploy gated on documented cross-team item(s) — see `cross_team_blockers[]` |
| `FAIL` | `false` | `false` | One or more critical checks failed and could not self-correct; review `quality-gate-report.md` and re-run |

After Phase 1 passes, Stage 9 prints the delivery summary inline. The pipeline ends here.
