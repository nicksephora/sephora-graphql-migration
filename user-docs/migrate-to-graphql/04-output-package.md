# 04 — Output Package Reference

After all 9 stages complete, the migration package lives at `<your-cwd>/<repo-name>-graphql-migration/`. This directory is **gitignored** in `sephora-enterprise-context` (see `.gitignore` line `*-graphql-migration/`) so it doesn't pollute the parent repo.

> See [diagrams/png/03-output-package-tree.png](./diagrams/png/03-output-package-tree.png) for a visual tree.

## Top-level layout

```
<repo-name>-graphql-migration/
├── 01-discovery/                       # Stage 1 outputs
├── 02-analysis/                        # Stage 2 outputs (BLOCKING gate at end)
├── 03-schema/                          # Stage 3 outputs (BLOCKING gate at end) — the validated schema lives here
├── 04-validation/                      # Stage 4 outputs ([GATE] + informational review)
├── 05-implementation/                  # Stage 5 outputs — DGS resolvers, DataLoaders, scalars, etc.
├── 06-tests/                           # Stage 6 outputs — federation, performance, executable tests + CI
├── 07-planning/                        # Stage 7 outputs (BLOCKING gate at end)
├── 08-security/                        # Stage 8 outputs (BLOCKING gate at end)
├── 09-quality-gate/                    # Stage 9 outputs ([GATE] + informational review)
└── standards_proposals/                # New shared types proposed for promotion to standard-components.md
```

## What's in each directory

### `01-discovery/`

| File | Format | Purpose |
|---|---|---|
| `discovery-report.md` | Markdown | Human-readable: repo metadata, framework, registry domain match, freshness |
| `discovery.json` | JSON | Structured input for downstream stages |

### `02-analysis/`

| File | Format | Purpose |
|---|---|---|
| `analysis-report.md` | Markdown | Comprehensive: spec types, endpoint counts, entity classification, scalar/enum opportunities, coordination needs |
| `analysis.json` | JSON | Structured input for Stage 3 |
| `endpoint-inventory.md` | Markdown | Full REST + GraphQL endpoint catalog with `<file>:<line>` citations |
| `entity-candidates.json` | JSON | Owned / extended / referenced classification |
| `subgraph-decision.md` | Markdown | Split-vs-monolith rationale with code evidence |

### `03-schema/`

| File | Format | Purpose |
|---|---|---|
| **`schema.graphql`** | GraphQL SDL | **The validated Federation 2.x schema — the primary deliverable** |
| `traceability-matrix.md` | Markdown | Every REST endpoint + existing DGS op → new GraphQL operation/field |
| `entity-extensions.md` | Markdown | All owned / extended / referenced entities + which federation directives are used |
| `deprecations.md` | Markdown | Every breaking change with replacement guidance |
| `anti-hallucination-report.md` | Markdown | Open Questions (OQ-1, OQ-2, ...) where ownership couldn't be 100% verified |
| `generation-summary.json` | JSON | Counts: types, fields, queries, mutations, federation directives, deprecations, traceability % |

### `04-validation/`

| File | Format | Purpose |
|---|---|---|
| `validation-report.md` | Markdown | Rule-by-rule audit (R1-R16), composition status, cross-team caveats |
| `auto-fixes.md` | Markdown | Every transformation the validator made on the human-approved schema, with before/after diffs |
| `composition-output.txt` | Text | Full `rover supergraph compose` output across all retry attempts |
| `validation-result.json` | JSON | `status`, `quality_score`, `cross_team_blockers[]`, `next_stage_ready` |

### `05-implementation/`

The full canonical Maven (or framework-equivalent) project layout. For Java/DGS:

```
05-implementation/
├── pom.xml                                     # COMPLETE drop-in (Rule 46), Rule 48 floor versions
├── .env.example                                # Every config key referenced by code (Rule 32)
├── README.md                                   # Wiring guide, file inventory, manual TODOs, cross-team blockers
└── src/
    ├── main/
    │   ├── java/com/sephora/services/<domain>/
    │   │   ├── <Service>Application.java       # Rule 31 entry point (@SpringBootApplication)
    │   │   ├── fetcher/                        # @DgsComponent — Query/Mutation resolvers
    │   │   ├── entityfetcher/                  # @DgsEntityFetcher — OWNED entities (Rule 45)
    │   │   ├── dataloader/                     # @DgsDataLoader — N+1 prevention on OWN datastore (Rule 45)
    │   │   ├── scalar/                         # @DgsScalar — custom scalars
    │   │   ├── exception/                      # DGS exception handler + Sephora Service Error Contract
    │   │   ├── tracing/                        # FederatedTracingInstrumentation (FTV1 inline)
    │   │   ├── config/                         # DGS config, SubgraphSecretInterceptor, Spring beans
    │   │   ├── service/                        # Service contract interfaces (replaced by source-repo classes on merge)
    │   │   └── model/                          # Typed model classes (Rule 34) — see README §5 manual TODO
    │   └── resources/
    │       ├── schema/<service>.graphqls       # BYTE-IDENTICAL to root schema.graphql (Rule 35)
    │       └── application.yml                 # COMPLETE config (Rule 46)
    └── test/java/com/sephora/services/<domain>/
        ├── fetcher/                            # Sample unit test
        └── entityfetcher/                      # Sample unit test (full suite at 06-tests/)
```

### `06-tests/`

```
06-tests/
├── federation/                                 # Federation integration tests
│   ├── SchemaIntrospectionTest.java
│   ├── EntityReferenceResolverTest.java        # _entities query for every OWNED entity
│   ├── CustomerExtensionResolverTest.java
│   ├── CompositionValidationIT.java            # Shells out to rover; auto-skips if ROVER_BIN unset
│   ├── KeyFieldValidationTest.java
│   ├── CrossSubgraphReferenceContractTest.java # Rule 45 — asserts NO resolution code for REFERENCED entities
│   └── resources/supergraph-stub.yaml
├── performance/
│   ├── k6/                                     # k6 load tests with embedded SLO assertions
│   │   ├── cart-query.js                       # p95 < 200ms
│   │   ├── checkout-mutation.js                # p95 < 1500ms
│   │   └── federation-traversal.js             # p95 < 600ms (must run against router)
│   ├── artillery/                              # Same scenarios in Artillery format
│   └── README.md                               # SLO matrix, env vars, tuning knobs, run instructions
├── executable/                                 # 5 sub-categories (a-e)
│   ├── a-unit/                                 # Per-fetcher unit tests + scalar coercion tests
│   ├── b-integration/CartGraphQLPipelineIT.java # Full @SpringBootTest + DgsQueryExecutor
│   ├── c-dataloader/                           # Per-loader 100-key batching contract + end-to-end test
│   ├── d-error-envelope/ErrorEnvelopeTest.java # All typed exceptions → expected extensions.code
│   └── e-authorization/AuthorizationDirectiveTest.java + SubgraphSecretInterceptor unit tests
├── ci/
│   ├── github-actions-workflow.yml             # 3 jobs: unit-and-integration / federation / performance-nightly
│   ├── jacoco-coverage-snippet.xml             # Line ≥ 80%, branch ≥ 70%, method ≥ 80%
│   └── maven-profiles-snippet.xml              # unit / integration / federation profiles
└── README.md                                   # Test inventory, how-to-run, coverage targets, known gaps
```

### `07-planning/`

| File | Format | Purpose |
|---|---|---|
| `migration-roadmap.md` | Markdown | 5 phases, 8-14 wks total, **Velocity Calibration appendix** comparing traditional vs Claude-Code-accelerated estimates |
| `rest-to-graphql-mapping.md` | Markdown | All 73 REST endpoints + 33 legacy DGS ops with status/complexity/parity/sunset |
| `client-impact-analysis.md` | Markdown | Client matrix with per-client effort split into focused-work-days vs calendar-weeks; Claude Code adoption status per client |
| `deprecation-plan.md` | Markdown | T-6 / T-4 / T-2 / T-1 / T-0 milestones, RFC 8594 Sunset cadence, rollback triggers |
| `fragment-patterns.md` | Markdown | Recommended client fragments (Cart, CartHeader, LineItem, OrderConfirmation, PaymentMethod, CustomerWithActiveCarts) with caching guidance |
| `planning-summary.json` | JSON | `phases[]`, `breaking_changes_total`, `consuming_clients[]`, `cross_team_blockers[]`, `velocity_basis: "claude_code_pipelines"` |

### `08-security/`

| File | Format | Purpose |
|---|---|---|
| `pii-report.md` | Markdown | Every PII field + `@pii` level placement |
| `ccpa-report.md` | Markdown | Right to Know / Delete / Opt-Out / data minimization findings + remediations |
| `pci-dss-report.md` | Markdown | Payment data audit; PAN exposure check; tokenization requirements |
| `authorization-recommendations.md` | Markdown | Per-operation auth directive recommendations + ownership-check patterns |
| `cost-complexity-report.md` | Markdown | Top expensive queries + recommended max depth/cost + rate-limit tiers |
| `n-plus-one-report.md` | Markdown | DataLoader inventory + risk score per relationship |
| `caching-strategy.md` | Markdown | Per-type TTLs + Redis integration + invalidation triggers |
| `security-cost-summary.md` | Markdown | Executive summary with security posture score (0-100) |
| `security-cost-result.json` | JSON | Structured result for Stage 9 quality gate |

### `09-quality-gate/`

| File | Format | Purpose |
|---|---|---|
| `quality-gate-report.md` | Markdown | **Primary deliverable** — Phase 1 (12-item checklist) + Phase 2 (self-correction audit) results with evidence |
| `quality-gate-result.json` | JSON | `overall_status`, `delivery_ready`, `production_deploy_ready`, `cross_team_blockers[]`, `code_level_action_items[]`, `recommended_next_steps[]` |
| `delivery-summary.md` | Markdown | One-page executive summary for stakeholders |
| `standard-component-proposals.md` | Markdown | Validation summary for any new shared types proposed in `standards_proposals/` |

### `standards_proposals/`

One file per proposed standard component. Each proposal includes:

- Type definition (enum / scalar / object)
- 6 qualification criteria responses (cross-subgraph reusability, domain-agnostic, stable, clear ownership, federation benefit, documented)
- Rationale + evidence
- Suggested location in `standard-components.md`
- Cross-team approval workflow

Stage 9 only emits a proposal here when ALL 6 criteria are met. Proposals that don't meet the criteria are documented but not promoted.

---

## Reading order for the implementation team

If you're picking up the migration package as the engineer who will execute it:

1. **`09-quality-gate/delivery-summary.md`** — start here for the one-page overview
2. **`07-planning/migration-roadmap.md`** — understand the 5 phases and the long pole
3. **`05-implementation/README.md`** — wiring guide for merging into your source repo
4. **`03-schema/schema.graphql`** — the contract you'll be implementing
5. **`07-planning/rest-to-graphql-mapping.md`** — figure out which legacy endpoint becomes which new GraphQL op
6. **`04-validation/validation-report.md`** — see any cross-team caveats before deploying
7. **`08-security/security-cost-summary.md`** — check for code-level remediation items (PCI / auth ownership checks)
8. **`06-tests/README.md`** — how to run the generated test suites

## Reading order for cross-team owners

If you've been pinged because your subgraph is in `cross_team_blockers[]`:

1. **`07-planning/migration-roadmap.md`** § Workstream that names you
2. **`04-validation/validation-result.json`** → `cross_team_blockers[].<your-workstream>` for the precise contract change required
3. **`07-planning/planning-summary.json`** → `phases[2].workstreams` for the timeline expectation
4. **[06-cross-team-coordination.md](./06-cross-team-coordination.md)** for the coordination playbook
