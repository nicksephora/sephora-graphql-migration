# 03 — Human Review Gates

The pipeline runs in **always-on review mode** with **7 human checkpoints**: 4 BLOCKING gates (`⏸`) where the pipeline halts until you Approve, and 3 informational gates (`👁`) where the pipeline continues but you can interrupt.

> See [diagrams/png/02-review-gate-flow.png](./diagrams/png/02-review-gate-flow.png) for the approve/reject loop pattern that applies to every BLOCKING gate.

## Gate matrix

| After Stage | Type | Reviewer | Time-box | What's at stake |
|---|---|---|---|---|
| 1 — Repo Discovery | 👁 show & continue | anyone | n/a (auto-continues) | Wrong repo / domain — easy to spot |
| 2 — Codebase Analysis | ⏸ **BLOCKING** | tech lead, domain owner | ~30 min | Incorrect endpoint/entity inventory propagates into a wrong schema |
| 3 — Schema Generation | ⏸ **BLOCKING** | GraphQL architect, consuming-team lead | 60-90 min | **Highest-leverage review.** Schema mistakes here become the federated contract — expensive to undo after Stage 5+ |
| 4 — Validator | 👁 show & continue | architect | ~10 min | Architect should see what auto-fixes the validator made on the human-approved schema |
| 7 — Migration Planner | ⏸ **BLOCKING** | EM + client teams | ~30 min | Wrong roadmap or deprecation cadence becomes a cross-team commitment |
| 8 — Security Analyzer | ⏸ **BLOCKING** | security / privacy | 30-60 min | Compliance signoff — once approved, security has accepted the schema's PII / PCI / auth posture |
| 9 — Quality Gate | 👁 show & continue | stakeholders | ~5 min | Final delivery summary — last chance to spot a documented but missed cross-team blocker |

---

## Approve / Reject mechanics

For every BLOCKING gate, Claude Code:

1. Prints a stage-specific summary inline (counts, flagged items, cross-team blockers).
2. Calls `AskUserQuestion` with two options:
   - **Approve (Recommended)** — proceed to next stage
   - **Reject — provide feedback** — type free-text feedback in the box that appears

On **Approve**: pipeline advances.

On **Reject**: Claude Code re-spawns the SAME stage's agent with the original prompt PLUS this line appended:

```
ADDITIONAL CONTEXT FROM HUMAN REVIEWER: <your feedback verbatim>
```

The agent re-runs incorporating your feedback, writes new outputs, and the gate fires again. Repeat until you Approve. There is no iteration limit — but pragmatically, 1-3 rounds of feedback is typical.

> See [diagrams/png/02-review-gate-flow.png](./diagrams/png/02-review-gate-flow.png).

---

## Stage 1 — Repo Discovery (👁 informational)

**You'll see:** a one-paragraph summary covering repo URL, default branch, detected language/framework, entity-registry domain match, graph context freshness.

**What to look at:**

- ✅ The repo URL is what you intended
- ✅ Detected framework matches what you expect (Java/DGS, TypeScript/Apollo, etc.)
- ✅ Domain match is sensible (or "NEW DOMAIN" if the service genuinely is new)
- ✅ Graph context is fresh (synced now / cached < 24h)

**If something's wrong:** hit `Esc` to stop the pipeline. There's no Reject option for an informational gate.

---

## Stage 2 — Codebase Analysis (⏸ BLOCKING)

**You'll see:**

- Spec type detected (GraphQL / OpenAPI / code-derived REST / dual)
- REST endpoint count (with a few representative examples)
- Entity candidates classified as **owned** / **extended** / **referenced** with file:line citations
- Subgraph split-vs-monolith decision and rationale
- Scalar/enum opportunities (count + examples)
- Migration coordination needs (which other subgraphs/teams are affected)

**Reviewer checklist (tech lead + domain owner):**

| Check | Why |
|---|---|
| Endpoint count matches your mental model (~73 for cart-service, etc.) | A wrong count means the analyzer missed or invented endpoints |
| Every "owned" entity is genuinely owned by this service | Wrong ownership in Stage 2 → wrong `@key` in Stage 3 → composition fail in Stage 4 |
| Every "referenced" entity matches the entity registry | Cart can't OWN Sku — Sku is owned by omni-product-service. Mistakes here are the most common Stage 3 defect |
| Subgraph split decision matches deployment reality | One-monolith vs three-subgraph is a federation-topology choice that's hard to undo |
| Cross-team list is exhaustive | A missing team becomes an unplanned blocker in Phase 2 |

**Common reasons to Reject:**

- "Endpoint X is missing — it lives in `<file>:<line>`"
- "Entity Y is classified as owned but it's actually owned by `<other-service>` — see `<evidence>`"
- "Subgraph decision is wrong — these modules are deployed separately, recommend split"
- "Coordination misses team `<team>` — they consume our `<endpoint>`"

---

## Stage 3 — Schema Generation (⏸ BLOCKING — highest-leverage review)

**You'll see:**

- Path to generated `schema.graphql`
- Counts: types / fields / queries / mutations / subscriptions
- Federation directives used: `@key`, `@shareable`, `@provides`, `@requires`, `@override`, `@inaccessible`, `@tag`
- Entity extensions added (which entities this subgraph extends, which fields)
- Deprecations introduced with replacement guidance
- Traceability matrix coverage % (REST endpoint → GraphQL field)
- Anti-hallucination warnings flagged as Open Questions (OQ-1, OQ-2, ...)

> See [diagrams/png/05-stage3-schema-review.png](./diagrams/png/05-stage3-schema-review.png) for the full review structure.

**Reviewer checklist (GraphQL architect + consuming-team lead):**

| Check | Looks like |
|---|---|
| **Counts plausible** | Cart subgraph: ~9 queries / ~40-50 mutations / 17 owned entities — orders of magnitude wrong → reject |
| **Rule 27 compliance** | Every entity has `<entityName>Id: ID!` (NOT `id: String!`) — `Cart.cartId`, `LineItem.lineItemId`, etc. |
| **Standard components adopted** | `Money @shareable` (not custom `Money` per-subgraph), `Address @shareable`, `StandardCurrencyCode` enum (not `String`), `EmailScalar` / `PhoneNumber` / `ZonedDateTime` for typed fields |
| **Auth directives correct (Rules 30/44/44b)** | `@policy([["recognized2"], ["recognized3"], ["loggedIn"]])` for clientId-match (not bare `[["recognized2"]]` which locks out higher-trust users); agent ops use `@requiresScopes(scopes:[["callCenterAgent"]])` |
| **Federation 2 syntax** | NO `@external`, NO `extend type` — every `type X @key(...)` is the federation 2 idiom |
| **Reference resolvers correct** | OWNED entities: full `@key`; EXTENDED Customer: `@key(fields: "clientId")` + only the cart-additive fields; REFERENCED Sku/MDMLocation/etc.: `@key(fields: "<id>", resolvable: false)` |
| **No domain bleed** | Cart subgraph doesn't define product attributes (those live in omni-product-service); doesn't own profile fields (those live in profile-service) |
| **MCP descriptions on root operations** | Every Query and Mutation has a multi-line `"""..."""` description that's actionable for AI agents |
| **Open Questions are acceptable** | OQ items are surfaced honestly. Decide which to resolve now (Reject + provide guidance) vs which to accept (Approve + log as a known-issue) |

**Common reasons to Reject:**

- "Order ownership is wrong — should be in order-service, not cart"
- "Field `Cart.customerId` should be removed; use `Customer @key(fields: \"clientId\")` extension instead"
- "Mutation `addItem` must be split into `addCartLineItem(lineItemType: ...)` per Rule 27 consolidation"
- "PaymentGroup should be a `union`, not 9 separate types"
- "Auth directive on `selectPaymentCard` should be `@policy([["loggedIn"]])` (saved-card lifecycle), not the OR set"

**This is the most consequential review in the pipeline.** Time-box it ~60-90 min and read the schema diff before deciding.

---

## Stage 4 — Schema Validator (👁 informational, after the GATE passes)

**You'll see:**

- Composition status (PASS / PASS-WITH-CROSS-TEAM-CAVEAT / FAIL)
- Quality score (0-100)
- Auto-fixes applied: rule → before → after for each transformation the validator made on the human-approved schema

**What to look at:**

- ✅ Every auto-fix is sensible — no surprise transformations of the schema you just approved
- ✅ Cross-team caveats are explicitly documented (not silently swallowed)
- ✅ Quality score ≥ 75 (lower means the schema needs revision; the gate would normally have failed)

**If an auto-fix is wrong:** hit `Esc` to stop. The architect can hand-edit the schema and rerun from Stage 4.

> If the GATE itself fails (3 retries exhausted), the pipeline stops automatically. Claude Code will ask the user how to proceed (one of: apply Rule 43 namespace renames + continue with documented cross-team caveat, stop entirely, or apply renames + drop @shareable).

---

## Stage 7 — Migration Planning (⏸ BLOCKING — cross-team coordination)

**You'll see:**

- Roadmap phases & duration (5 phases, **8-14 weeks total** with Claude-Code-accelerated velocity)
- REST endpoints scheduled for deprecation with Sunset dates
- Client impact summary: which consuming repos / teams are affected, breaking-change count per consumer
- Deprecation plan highlights (any high-risk migrations)
- Fragment pattern recommendations for clients

**Reviewer checklist (EM + client team leads):**

| Check | What to look for |
|---|---|
| **Total duration** is 8-14 wks (NOT 24-30 wks) | If you see traditional sprint estimates, the velocity calibration didn't apply — reject and ask for recalibration |
| Long pole is correctly identified | Almost always a **calendar-bound** cross-team workstream (e.g., profile-service Address @shareable adoption) — NOT engineering work |
| Client effort estimates are split into focused-work-days vs calendar-weeks | iOS / Android calendar windows are NOT compressible by Claude Code (App Store / Play Store review) |
| Deprecation cadence is the compressed T-6 / T-4 / T-2 / T-1 / T-0 (6-8 wks), NOT T-12 / T-8 / T-4 / T-1 (12 wks) | The compressed cadence is correct for Claude Code workflows |
| Per-client Claude Code adoption matrix is realistic | Don't assume every client team has adopted Claude Code; some still operate on traditional velocity |
| All HIGH/BLOCKING cross-team items from Stages 4 + 8 are surfaced in the executive summary | If anything's missing, the planner skipped it |

**Common reasons to Reject:**

- "iOS calendar window should be 3-4 wks, not 1 wk — App Store review takes longer for our app"
- "Add team `<team>` to Phase 2 workstreams — they consume our `<endpoint>` and we missed them in Stage 2"
- "Deprecation T-2 milestone should block new clients via 410, not 299 — current language is too soft"
- "Phase 2 escalation trigger should fire at week 2, not week 3 — profile-service usually needs 4+ wks lead time"

---

## Stage 8 — Security Analyzer (⏸ BLOCKING — compliance signoff)

**You'll see:**

- PII fields detected with field path + recommended `@pii(level: STANDARD|RESTRICTED|REGULATED)` placement
- CCPA findings (any consumer-rights gaps)
- PCI-DSS findings (any payment data exposure)
- Authorization recommendations (which fields/types need additional `@authenticated` / `@requiresScopes` / `@policy`)
- Query complexity score + recommended max-depth / max-cost limits
- N+1 risks identified + DataLoader implementations proposed
- Caching strategy (TTLs, invalidation triggers)

**Reviewer checklist (security / privacy):**

| Check | Why |
|---|---|
| Every PII field is annotated at the correct level | `STANDARD` (name, address) vs `RESTRICTED` (last4 of card, partial PAN) vs `REGULATED` (full PAN, CVV) |
| **NO raw PAN exposure** anywhere in the schema (output side) | PCI-CRIT — even if your service stores last4 only, a derived field could leak |
| Authorization directives match operation sensitivity | Cart-modify ops: `@policy(loggedIn-OR-set)`. Saved-card ops: `@policy([["loggedIn"]])`. Agent ops: `@requiresScopes([["callCenterAgent"]])`. NO `[["client"]]` (anti-pattern) |
| CCPA gaps have remediations (not just descriptions) | E.g., "no cart-aggregate purge mutation for Right-to-Delete — coordinate with profile-service SAR workflow" |
| Cost limits are realistic | Max depth 8 + max cost 150 are reasonable defaults; loosen for genuine business need only |
| Rate limits per client tier match Sephora policy | Anonymous 60/min, recognized2/3 120/min, loggedIn 200/min, callCenterAgent 600/min |

**Common reasons to Reject:**

- "Field `<X>` is PII (free-text, customer-supplied) and missing `@pii(level: STANDARD)`"
- "PCI-CRIT — `cardNumber` field can leak full PAN; must enforce last4 masking at resolver level too, not just schema annotation"
- "Resolver-level ownership check missing on `addCartPayment` — `input.clientId` must match `JWT.clientId`"
- "Max query depth 10 is too high; cap at 8"

**Once you Approve, security has signed off.** This is the formal compliance gate before delivery.

---

## Stage 9 — Quality Gate (👁 show & continue, after the automated `[GATE]` passes)

**You'll see:**

- Pass/fail per checklist item (12 Phase-1 items + Phase-2 self-correction audit)
- Self-correction audit result (any items the agent fixed during the audit)
- Final delivery package with paths
- Cross-team coordination items carried forward (deploy gates)
- Code-level remediation items for the implementation team
- Recommended next steps

**What to look at:**

- ✅ `overall_status` is `PASS` or `PASS-WITH-CAVEATS` (not `FAIL`)
- ✅ Cross-team blockers are explicitly listed in the `cross_team_blockers[]` JSON, not silently dropped
- ✅ Code-level action items match what Stage 8 flagged as HIGH/CRITICAL
- ✅ The 5-phase migration roadmap reference is at the top of the next-steps block

**If `overall_status` is `FAIL`:** read the failures in `quality-gate-report.md`. The agent may have already attempted self-correction; if so, the failures listed are ones it could not fix automatically. Hand-fix and re-run from Stage 9.

**If you spot a missed cross-team blocker** (e.g., the Stage 4 validator flagged a federation conflict that didn't make it into the Stage 9 carry-forward): hit `Esc` and re-run Stage 9 — the audit may have been too quick.
