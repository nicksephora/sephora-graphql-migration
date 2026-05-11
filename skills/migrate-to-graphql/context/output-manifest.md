# Migration Output Manifest

All artifacts are generated in `{service-name}-graphql-migration/` at the working directory root.

## Core Files (8 — Always Generate)

| File | Purpose |
|------|---------|
| `schema.graphql` | Federation 2 GraphQL schema |
| `MIGRATION-SUMMARY.md` | Executive summary: timeline (6-8 weeks), risks, rollback plan |
| `README.md` | Package overview, quick start, tech stack, prerequisites |
| `CHANGELOG.md` | All schema changes consolidated chronologically |
| `SCHEMA-VALIDATION-REPORT.md` | Quality metrics, validation results (100/100 score) |
| `JSON-FIELDS-PLATFORM-REVIEW.md` | Platform governance for JSON scalars (if schema uses JSON) |
| `DGS-IMPLEMENTATION.md` | Netflix DGS resolver code examples (Java projects) |
| `IMPLEMENTATION-CHECKLIST.md` | Phase-organized developer tasks (Phases 2-4) |

## Migration Planning Files (5 — Always Generate)

| File | Purpose |
|------|---------|
| `FEDERATION-DESIGN.md` | Entity ownership, reference resolvers, DataLoader patterns, deployment |
| `MIGRATION-ROADMAP.md` | 4-phase timeline, Gantt chart, risk register, rollback strategy |
| `COMPOSITION-VALIDATION-REPORT.md` | Supergraph composition results, entity key validation |
| `CLIENT-IMPACT-ANALYSIS.md` | Client inventory, migration effort, deprecation timeline |
| `REST-TO-GRAPHQL-MAPPING.md` | Side-by-side REST vs GraphQL with before/after examples |

## Federation Tracing Files (2-3 — Always Generate for DGS/Java)

| File | Purpose |
|------|---------|
| `FEDERATION-TRACING-SETUP.md` | Router architecture, FTV1 protocol, subgraph minimal config |
| `CORRECTED-ARCHITECTURE-SUMMARY.md` | Before/after correction (subgraph → Router owns Studio) |
| `FEDERATION-TRACING-SUMMARY.md` | Optional quick reference for developers |

## Additional Files (Always Generate)

| File | Purpose |
|------|---------|
| `COST-DIRECTIVE-GUIDE.md` | @cost weight scale, per-field rationale, tuning guide |
| `FRAGMENT-PATTERNS.md` | Cross-subgraph fragment composition examples for clients |
| `ERROR-IMPLEMENTATION-CHECKLIST.md` | Error formatting implementation checklist |
| `FEDERATION-TRACING-CHECKLIST.md` | Tracing implementation checklist |
| `IMPLEMENTATION-GUIDE.md` | Framework-specific quick start, architecture, file structure, testing, deployment |

## Conditional Files

| File | When |
|------|------|
| `SCHEMA-COORDINATION-SUMMARY.md` | Multi-service migrations coordinating via federation |
| `standards_proposals/STANDARD-COMPONENT-PROPOSAL-{Name}.md` | When enum/scalar/value-object meets all 6 qualification criteria |
| `AUTH-CATALOG-ADDITIONS.md` | When schema uses any `@requiresScopes` or `@policy` identifier not yet in `authorization-policies.md`. Two sections — `## Scopes / Roles to Add` (table: identifier, issuing IdP, criteria, used by) and `## Policies to Add` (table: identifier, criteria, required variables, used by). Lives at migration-package root, NOT under `standards_proposals/` (operational catalog gap, not a standards proposal). |
| `DEPRECATION-PLAN.md` | REST deprecation timeline and communication plan |

## Generated Subdirectories

| Directory | Contents |
|-----------|----------|
| `implementation/` | Production-ready code (resolvers, dataloaders, datasources, models, tests, config) |
| `PERFORMANCE-TESTING/` | k6 load tests, Artillery configs, benchmark scripts |
| `PERFORMANCE-TESTING/k6/` | k6-specific load test scenarios |
| `security-validation/` | Security report, directives patch, data masking utilities |
| `cost-performance/` | Cost estimation, performance analysis, caching strategy, DataLoader code |
| `standards_proposals/` | Platform standard proposals |
| `__tests__/` | Federation and integration tests (TypeScript/Python/Rust; Java uses `implementation/src/test/`) |

## Output Location Rules

- **CORRECT**: `{service-name}-graphql-migration/` at project root
- **WRONG**: `outputs/`, `graph_context/...`, `/tmp/`

## Documentation Principles

- Generate the complete package (Core + Planning + Federation Tracing + Proposals)
- Consolidate changes in CHANGELOG.md (no individual change docs)
- Keep implementation guides for engineers
- Separate platform governance docs
- No client migration guides (removed in v3.0.0)
- Standard component proposals are deliverables (not in graph_context)
- No individual `YYYY-MM-DD-{change-name}.md` files
- No verbose schema comments (governance in separate docs)
- No Apollo Studio config in subgraph (Router handles it)
