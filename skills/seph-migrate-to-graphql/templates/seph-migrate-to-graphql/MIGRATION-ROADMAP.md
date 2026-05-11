# GraphQL Migration Roadmap

**Service:** {{REPO_NAME}}
**Generated:** {{GENERATED_DATE}}
**GraphQL Schema Version:** 1.0.0

> **Velocity assumption**: This roadmap assumes Claude Code agent pipelines execute the engineering work. Estimates are NOT traditional sprint plans. See "Velocity Calibration" appendix at the end for traditional-vs-Claude-Code comparisons.

> **What is calendar-bound vs labor-bound**:
> - **Labor-bound** (compressible by Claude Code): code generation, test generation, single-team refactor, schema iteration, build/config wiring
> - **Calendar-bound** (NOT compressible): cross-team meetings, RFC review cycles, production soak periods, client team scheduling, App Store / Play Store review

---

## Executive Summary

**Migration Scope:**
- REST Endpoints: {{ENDPOINTS_COUNT}}
- GraphQL Types: {{SCHEMA_TYPES}}
- GraphQL Queries: {{SCHEMA_QUERIES}}
- GraphQL Mutations: {{SCHEMA_MUTATIONS}}

**Timeline (Claude Code-accelerated):** **{{TOTAL_BEST_WEEKS}} – {{TOTAL_PESSIMISTIC_WEEKS}} weeks** (best / expected {{TOTAL_EXPECTED_WEEKS}} / pessimistic). Long pole is **{{LONG_POLE_PHASE}}** ({{LONG_POLE_REASON}}) — calendar-bound, not labor-bound.
**Risk Level:** {{RISK_LEVEL}}
**Team Size:** {{TEAM_SIZE}} engineers + Claude Code agent pipelines

**Cross-team coordination items (BLOCKING / HIGH):** {{CROSS_TEAM_BLOCKERS_SUMMARY}}

---

## Migration Phases

> **Calibration**: Stages 3, 5, and 6 of the `seph-migrate-to-graphql` skill have already generated the schema, resolvers, DataLoaders, scalars, error handlers, federation tracing, and test suites. Phase 1 below is **wiring + delegation stubs + smoke testing**, NOT greenfield implementation. Treat any phase estimate that looks like a traditional sprint plan as a bug.

### Phase 1: Foundation (~{{P1_WEEKS}} weeks — labor-bound)

**Objective:** Wire the migration package into the source repo, replace legacy REST/standalone-DGS surface, deploy as standalone subgraph (NOT yet federated to supergraph).

**Tasks:**
1. Replace source repo `schema.graphqls` with the validated schema from `03-schema/schema.graphql`
2. Merge generated DGS code (`05-implementation/`) into existing Maven multi-module structure
3. Wire generated fetcher constructor injections to existing service-layer beans (replace migration-package service contract interfaces with source-repo service classes)
4. Replace `Object` resolver return types with typed model classes (Rule 34) — either wire `dgs-codegen-maven-plugin` or hand-write models
5. Register custom scalars (`ZonedDateTimeScalar`, `EmailScalar`, `PhoneNumberScalar`, `URLScalar`) and drop legacy/dead scalars (e.g., `DataTimeScalar` typo)
6. Wire DGS exception handler with Sephora Service Error Contract (context ID per domain)
7. Register all DataLoaders in DGS DataLoader registry
8. Enable federated tracing (FTV1 inline, NOT direct Studio reporting)
9. Confirm `SubgraphSecretInterceptor` ordering against existing JWT filter chain on `/graphql`
10. Run smoke tests against local commercetools sandbox (or dev)
11. Verify all generated tests pass (unit + integration + federation suites from `06-tests/`)

**Deliverables:**
- Source repo on `feature/graphql-migration` branch with all generated artifacts merged
- Local-run smoke test passing
- All generated tests green in CI

**Success Criteria:**
- ✅ Source repo builds and starts (Rule 31 entry point boots)
- ✅ Schema served at `/graphql` matches generated schema byte-for-byte (Rule 35)
- ✅ All test suites pass (line ≥ 80%, branch ≥ 70%)
- ✅ Standalone composition validates (`rover supergraph compose` against local stub)

**Rollback:** Delete feature branch (no production impact).

---

### Phase 2: Cross-Team Coordination ({{P2_WEEKS_BEST}} – {{P2_WEEKS_PESSIMISTIC}} weeks — long pole, calendar-bound)

**Objective:** Resolve cross-subgraph blockers identified during Stages 4 and 8.

> **Calibration**: This phase is bound by other teams' calendars and RFC cycles, NOT engineering velocity. Compressible to ~{{P2_WEEKS_BEST}} weeks IF blocked teams adopt Claude Code; expands to ~{{P2_WEEKS_PESSIMISTIC}} weeks if they don't.

**Workstreams (run in parallel):**
{{CROSS_TEAM_WORKSTREAMS_TABLE}}

**Escalation trigger:** If any HIGH/BLOCKING workstream has no PR by Phase 2 week 3, escalate to Architecture Council.

**Deliverables:**
- All cross-subgraph blockers resolved or formally accepted as deploy-gates
- Coordination tickets closed in each owning team's backlog
- Updated `validation-result.json` → `cross_team_blockers[]` reflects resolutions

**Success Criteria:**
- ✅ Federated composition with current supergraph PASSES (no remaining `INVALID_FIELD_SHARING` / `TYPE_KIND_MISMATCH` errors)
- ✅ Architecture Council sign-off on remaining acceptable cross-team caveats

---

### Phase 3: Federation Onboarding (~{{P3_DAYS}} days — tooling-bound)

**Objective:** Register the subgraph in the supergraph via GraphOS; open dual-publish window for clients.

**Tasks:**
1. Register subgraph in GraphOS (`rover subgraph publish`)
2. Confirm composition succeeds in GraphOS Studio
3. Set up canary routing (Apollo Router config: 1% → 5% → 25% → 50% → 100%)
4. Enable subgraph health checks and SLI/SLO dashboards
5. Begin dual-publish window: legacy REST + standalone DGS + new federated subgraph all serving traffic

**Deliverables:**
- Subgraph registered and composing in GraphOS
- Apollo Router canary configuration deployed
- Dashboards live

**Success Criteria:**
- ✅ GraphOS composition green
- ✅ Canary 100% rollout completes with error rate < 1%
- ✅ Federated p95 < legacy p95

**Rollback:** Pull subgraph from GraphOS (router falls back to legacy routing); takes < 5 min.

---

### Phase 4: Client Migration & Deprecation ({{P4_WEEKS}} weeks — mixed)

**Objective:** Migrate consuming clients from REST + standalone GraphQL to federated supergraph queries.

> **Calibration per client**: 3-5 days of focused work (compressible if client team adopts Claude Code) + 1-3 weeks of calendar time for QA + App Store / Play Store review (NOT compressible).

**Per-client matrix:**
{{CLIENT_MIGRATION_MATRIX}}

**Tasks:**
1. Publish GraphQL fragment patterns and migration guides for each client
2. Add `@deprecated(reason: ..., sunset: "...")` to all REST endpoints and legacy GraphQL fields per `deprecation-plan.md` cadence (T-6 / T-4 / T-2 / T-1 milestones)
3. Each client team migrates queries; PR review and QA cycle per client
4. Monitor REST + legacy-GraphQL traffic decline
5. Block new clients from REST after T-2 milestone (HTTP 410 Gone for new API keys)

**Deliverables:**
- Client migration guides published
- Per-client PRs merged
- Sunset milestones met

**Success Criteria:**
- ✅ All internal clients migrated to GraphQL
- ✅ REST traffic < 5% of total
- ✅ Zero P0/P1 incidents during migration

---

### Phase 5: Legacy Decommission (~{{P5_WEEKS}} weeks — labor-bound + 14-day soak)

**Objective:** Remove deprecated REST endpoints and legacy DGS schema.

**Tasks:**
1. After T-1 milestone with traffic < 1%, schedule decommission window
2. Delete REST controller code, legacy `schema.graphqls`, REST tests, REST clients
3. 14-day production observation gate (no rollback artifacts touched)
4. Final removal of legacy code from source repo

**Deliverables:**
- REST + legacy DGS surfaces removed
- Source repo is fully-federated subgraph only

**Success Criteria:**
- ✅ Zero REST traffic for 14 days
- ✅ All legacy code removed
- ✅ Final architecture matches target-state ADR

---

## Risk Assessment & Mitigation

### High-Risk Areas

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Cross-team blocker (e.g., shared value-object standardization) | High | Medium | Workstream-2A early kickoff in Phase 1; escalation trigger at Phase 2 week 3 |
| Schema breaking changes affecting clients | High | Medium | Comprehensive deprecation plan with T-6/T-4/T-2/T-1 cadence; dual-publish window |
| Performance degradation under federation | High | Low | DataLoaders for all OWNED-entity relationships; query depth/cost limits enforced at router; load tests in `06-tests/performance/` |
| Client migration delays (calendar-bound clients) | Medium | High | Early client engagement; per-client Claude Code adoption assessment; parallel-API window sized per client |
| Inverted federation control flow (subgraph A calls subgraph B for data B owns) | High | Low | Rule 42 audit at code-generator stage; Apollo Router query-plan inspection in canary |
| Auth directive misapplication (`recognized2` locking out `loggedIn` users) | High | Medium | Rule 44b enforced at schema-validator and quality-gate; canonical OR-set pattern documented in `fragment-patterns.md` |

### Mitigation Strategies

**Cross-team blockers:** Document as `cross_team_blockers[]` with `deploy_blocking: true/false` flags. Phase 1 can proceed in parallel with Phase 2 — federation onboarding cannot.

**Performance:** DataLoaders configured for all OWNED-entity relationships. Apollo Router `demand_control` enforces `@cost` and depth limits. Redis cache invalidation on cart mutations.

**Client migration:** Per-client effort estimate split into `focused_work_days` + `calendar_weeks`. App Store / Play Store review windows are NOT compressible by Claude Code.

---

## Success Metrics

### Phase 1 (Foundation — Claude Code labor-bound)
- ✅ All generated artifacts merged into source repo
- ✅ Standalone composition green
- ✅ Smoke + generated tests pass

### Phase 2 (Cross-Team Coordination — calendar-bound long pole)
- ✅ All deploy-blocking workstreams resolved
- ✅ Federated composition green

### Phase 3 (Federation Onboarding — tooling-bound)
- ✅ GraphOS canary 100% complete
- ✅ Federated p95 ≤ legacy p95

### Phase 4 (Client Migration — mixed)
- ✅ Client migration ≥ 95%
- ✅ REST traffic < 5%

### Phase 5 (Decommission — labor + 14-day soak)
- ✅ Zero REST traffic for 14 days
- ✅ Legacy code removed

---

## Team Responsibilities

| Role | Responsibilities |
|------|-----------------|
| **Subgraph owner** | Phase 1 wiring, smoke tests, Phase 3 GraphOS onboarding, Phase 5 decommission. Drives Claude Code agent pipelines. |
| **Cross-team owners** (per workstream) | Phase 2 — resolve their workstream's blockers. Encouraged to adopt Claude Code for their portion. |
| **DevOps** | Apollo Router config, GraphOS environment setup, dashboards, canary rollout. |
| **QE Lead** | Test plan execution, performance baselines, canary metric review. |
| **Architecture Council** | Phase 3 federation onboarding sign-off; Phase 2 escalation arbitration. |
| **Client team leads** | Phase 4 — migrate their clients. Per-client Claude Code adoption assessment. |

---

## Timeline

```mermaid
gantt
    title GraphQL Migration Timeline (Claude Code-accelerated)
    dateFormat  YYYY-MM-DD
    axisFormat  W%U
    section Phase 1 (labor)
    Foundation                          :p1, {{P1_START}}, {{P1_DURATION}}
    section Phase 2 (calendar — long pole)
    Cross-team coordination             :p2, after p1, {{P2_DURATION}}
    section Phase 3 (tooling)
    Federation onboarding               :p3, after p2, {{P3_DURATION}}
    section Phase 4 (mixed)
    Client migration & deprecation      :p4, after p3, {{P4_DURATION}}
    section Phase 5 (labor + soak)
    Legacy decommission                 :p5, after p4, {{P5_DURATION}}
```

**Total Duration (Claude Code-accelerated):** {{TOTAL_BEST_WEEKS}} weeks (best) / {{TOTAL_EXPECTED_WEEKS}} weeks (expected) / {{TOTAL_PESSIMISTIC_WEEKS}} weeks (pessimistic).

---

## Velocity Calibration Appendix

This roadmap is calibrated for Claude Code agent pipeline execution per `agents/sephora-gql-migration-planner.md` "Velocity Calibration" section.

### Phase-by-phase comparison

| Phase | Traditional estimate | Claude-Code-accelerated | Bound by | Compressible? |
|---|---|---|---|---|
| 1. Foundation | 4-6 wks | **{{P1_WEEKS}} wks** | labor (code already generated by Stages 5+6) | ✅ Yes |
| 2. Cross-team coordination | 8-14 wks | **{{P2_WEEKS_BEST}}-{{P2_WEEKS_PESSIMISTIC}} wks** (best/pessimistic) | calendar (meetings, RFCs) | ⚠️ Partial — depends on owning teams' Claude Code adoption |
| 3. Federation onboarding | 3 wks | **~{{P3_DAYS}} days** | tooling (rover + GraphOS + canary) | ✅ Yes |
| 4. Client migration | 6-8 wks | **{{P4_WEEKS}} wks** | mixed (3-5 days work + 2-3 wks App Store cycle for iOS) | ⚠️ Partial — App Store / Play Store windows fixed |
| 5. Decommission | 3-5 wks | **~{{P5_WEEKS}} wks** (3-5 days labor + 14-day observation gate) | calendar (soak) | ⚠️ Partial — soak period fixed for risk reasons |
| **TOTAL** | **24-30 wks** | **{{TOTAL_BEST_WEEKS}} / {{TOTAL_EXPECTED_WEEKS}} / {{TOTAL_PESSIMISTIC_WEEKS}} wks** | mixed | mostly yes |

### Multipliers used (from agent spec)

- Greenfield code generation: 4-8 wks → **0.5-1 wk** (already done)
- Test suite generation: 3-6 wks → **0.5-1 wk** (already done)
- Schema design + iteration: 2-4 wks → **0.5-1 wk** (already done)
- Single-team refactor: 2-4 wks → **3-5 days**
- Cross-team coordination: 2-4 wks → **1-2 wks** (NOT compressible — meetings dominate)
- Client team migration (per client): 2-4 wks → **3-5 days work + 1-2 wks calendar** (compressible if client adopts CC)
- Production rollout: 2-4 wks → **1-2 wks** (NOT compressible — soak periods are risk-sized, not labor-sized)
- Composition validation + GraphOS: 1-2 wks → **2-3 days**
- Cross-team blocker (other team must adopt @shareable): 6-12 wks → **2-4 wks** (compressible if they adopt CC)
- Deprecation calendar window (Sunset → hard removal): 8-12 wks → **6-8 wks**

### Per-client Claude Code adoption assessment

{{CLIENT_CLAUDE_CODE_ADOPTION_TABLE}}

---

## Next Steps

1. **Immediate (This Week):**
   - [ ] Review this roadmap with cart team + Architecture Council
   - [ ] File coordination tickets for the {{CROSS_TEAM_BLOCKER_COUNT}} cross-team workstreams (longest pole first)
   - [ ] Spawn Claude Code in source repo with this migration package as input for Phase 1 execution

2. **Short-term (Next 1-2 weeks):**
   - [ ] Complete Phase 1 (Foundation)
   - [ ] Cross-team kickoffs for all Phase 2 workstreams

3. **Medium-term:**
   - [ ] Drive Phase 2 to closure with weekly stand-downs per workstream
   - [ ] Begin Phase 3 federation onboarding when Phase 2 deploy-blocking items clear

---

## Questions & Decisions

**Open Questions:**
{{OPEN_QUESTIONS}}

**Decisions Made:**
{{DECISIONS_MADE}}
