# 06 — Cross-Team Coordination

The migration pipeline frequently surfaces conflicts that **cannot be fixed inside the migrating subgraph alone**. This page is the playbook for handling those.

> See [diagrams/png/04-cross-team-coordination.png](./diagrams/png/04-cross-team-coordination.png) for how blockers propagate from Stage 4 through to delivery.

## The canonical example

**Stage 4 federated composition fails with:**
```
INVALID_FIELD_SHARING: Address.addressLine1 resolved from
                       cart-checkout-service AND profile-service
                       (profile-service defines Address WITHOUT @shareable).
```

This is **not a cart-side bug**. The cart subgraph correctly adopted `Address @shareable` per `standard-components.md`. The conflict exists because `profile-service` owns a non-`@shareable` `Address` with a legacy field shape (`countryCode`, `stateCode`, `typeCode`).

The fix lives in **profile-service**, not in cart. But cart can't ship into the supergraph until profile-service migrates.

## How the skill handles it

The pipeline doesn't pretend the blocker doesn't exist:

1. **Stage 4 validator** detects it during composition and classifies it. If the conflict is in a type owned by another team, it:
   - Sets `validation-result.json` → `status: "PASS-WITH-CROSS-TEAM-CAVEAT"`
   - Adds the conflict to `cross_team_blockers[]` with: `{type, entity, owner, required_action, deploy_blocking}`
   - Sets `next_stage_ready: true` so downstream stages can run
2. **Stage 7 planner** carries the blocker into `planning-summary.json` → `cross_team_blockers[]` AND adds a Phase 2 workstream to `migration-roadmap.md` with the owning team named, an estimated duration (Claude-Code-accelerated), and an escalation trigger.
3. **Stage 8 security analyzer** carries the blocker into `security-cost-result.json` (it doesn't go away just because security ran).
4. **Stage 9 quality gate** surfaces the blocker in `quality-gate-result.json` and `delivery-summary.md` with `production_deploy_ready: false` until the blocker clears.

This means: **you can run the pipeline today, ship the migration package, and start Phase 1 wiring** — even though Phase 3 federation onboarding is gated.

---

## What "cross_team_blocker" means in practice

Each blocker has a structured shape in `validation-result.json`:

```json
{
  "type": "shareable_value_object_conflict",
  "entity": "Address",
  "owner": "profile-service",
  "required_action": "profile-service must adopt @shareable + canonical shape per standard-components.md",
  "deploy_blocking": true,
  "details": {
    "current_supergraph_shape": ["countryCode", "stateCode", "typeCode", "..."],
    "required_canonical_shape": ["country: StandardCountry!", "state", "..."],
    "rejected_workaround": "Renaming cart-side to CartAddress would propagate legacy debt forever",
    "downstream_impact": "Phase 3 federation onboarding blocked"
  }
}
```

The fields you'll use most:

| Field | Use |
|---|---|
| `owner` | Identifies the team to coordinate with |
| `required_action` | The exact contract change you're asking for |
| `deploy_blocking` | If `true`, the migration cannot complete Phase 3 until resolved |
| `details.rejected_workaround` | Why we can't just hack around it locally — useful for the conversation |
| `details.downstream_impact` | What part of the rollout is gated, for prioritization |

---

## Coordination playbook

When the skill surfaces a `cross_team_blocker`, follow this:

### 1. Read the artifacts

- `04-validation/validation-result.json` → `cross_team_blockers[]`
- `07-planning/migration-roadmap.md` → Phase 2 workstreams table
- `07-planning/planning-summary.json` → `phases[2].workstreams.<workstream-id>`

### 2. File a coordination ticket

Open a ticket in the **owning team's** backlog (NOT yours). The ticket should include:

- **Title**: `[Federation] Adopt @shareable on Address — blocking <your-service> migration`
- **Description**: paste the relevant `cross_team_blockers[]` entry verbatim, plus a link to:
  - `04-validation/validation-report.md` § "Cross-Team Coordination Required"
  - `standard-components.md` section defining the canonical shape
  - The composition error snippet (4-line `INVALID_FIELD_SHARING:` block)
- **Acceptance criteria**: copy the `required_action` field
- **Estimated effort**: per the planner's velocity calibration (typically 2-4 wks if they adopt Claude Code; 6-12 wks if they don't)
- **Deploy gate impact**: if `deploy_blocking: true`, name your migration as a downstream consumer
- **Tag**: `cross-subgraph-coordination`, `<your-subgraph>`, `federation`

### 3. Bring in Architecture Council if needed

The skill embeds an **escalation trigger** at Phase 2 week 3 in the roadmap. If by week 3 the owning team hasn't opened a PR, escalate to the Architecture Council (the canonical decision-makers for federation contract changes).

Architecture Council can:
- Re-prioritize the owning team's backlog
- Approve a temporary workaround (rare — usually pollutes the supergraph)
- Adjust the deploy-blocking flag (e.g., approve a `@shareable` shim in the supergraph router)
- Re-assign ownership if the entity classification was wrong in the registry

### 4. Spawn Claude Code in the owning team's repo

If the owning team has access to Claude Code, spawn the agent in their repo with a focused prompt. Example:

```
The cart-checkout-service migration (link to migration-roadmap.md Phase 2 Workstream 2A)
requires profile-service to adopt @shareable on the Address type with the canonical
shape per standard-components.md.

Read:
- ~/.claude/skills/seph-migrate-to-graphql/graph_context/standards/standard-components.md
- The Address conflict at <link to 04-validation/validation-report.md>

Then:
1. Update profile-service's Address type to:
   - Add @shareable
   - Adopt the canonical 9-field shape (drop legacy countryCode/stateCode/statusCode/typeCode
     or @deprecate them as aliases during migration)
   - Add @pii(level: STANDARD) annotations on the PII fields
2. Run rover composition validation against the local supergraph
3. Open a PR
```

This is typically 3-5 days of focused work for an experienced engineer using Claude Code, vs 6-12 weeks of traditional sprint time.

### 5. Track resolution back to your migration

When the owning team merges + deploys their fix:

1. Re-run the migration's Stage 4 (`sephora-gql-schema-validator`) — composition should now PASS without the cross-team caveat
2. Update `validation-result.json` → remove the entry from `cross_team_blockers[]`
3. Re-run Stage 9 to confirm `production_deploy_ready: true`
4. Now begin Phase 3 (federation onboarding)

---

## Common cross-team blocker types

| Type | Owner pattern | Typical resolution |
|---|---|---|
| `shareable_value_object_conflict` | The non-`@shareable` owner of a type that should be `@shareable` | Owning team adds `@shareable` + adopts canonical shape |
| `entity_ownership_dispute` | Two subgraphs both claim ownership of an entity | Architecture Council arbitrates; entity registry updated |
| `deprecated_entity_still_referenced` | The team that owns the deprecated entity (e.g., `Store` → `MDMLocation`) | Owning team finalizes deprecation; downstream services migrate references |
| `key_field_mismatch` | The owner declares `@key(fields: "x")` but downstream subgraphs reference it as `@key(fields: "y")` | Owning team and consumers align on the canonical key |
| `inverted_relationship` | A subgraph declares a field whose data lives elsewhere (Rule 42 violation) | Refactor the relationship to live on the subgraph that owns the join semantics |

---

## Anti-patterns when handling blockers

❌ **Renaming your subgraph's type to escape the conflict**
   E.g., `Address` → `CartAddress`. This makes composition pass but propagates the legacy debt forever — every future subgraph that adopts the canonical type hits the same conflict.

❌ **Silently dropping the `@shareable` on the cart side**
   Same problem in reverse — your subgraph now diverges from `standard-components.md` and pollutes the supergraph.

❌ **Hand-editing `validation-result.json` to remove the blocker**
   The audit trail matters. Stage 9 quality gate looks for unresolved blockers in the JSON. Hand-editing creates a misleading delivery report.

❌ **Proceeding to Phase 3 deployment without resolving deploy-blocking items**
   Federation composition will fail at the Apollo Router and break the supergraph for all consumers.

❌ **Assuming the owning team will "just see it" without a ticket**
   Even with the artifacts in your migration package, the owning team won't act without a tracked work item in their backlog. File the ticket.

---

## Architecture Council escalation

When to escalate:

- Phase 2 week 3 reached with no PR from the owning team
- Owning team disputes the contract change request
- The conflict requires a registry change (entity ownership) that's outside any single team's authority
- Multiple migrations are blocked on the same owning team's adoption (back-pressure justifies prioritization)

How to escalate:

1. Subject: `[Architecture Council] Federation deploy-block on <your-service> — <owner-team> coordination`
2. Body: link to your `validation-result.json` cross-team blocker entry + the owning team's ticket (if filed) + the requested adjudication
3. Forum: depends on your org — typically the Architecture Council Slack channel + a calendar invite for the next standing meeting if urgent

Architecture Council has authority to approve workarounds, re-prioritize backlogs, and update the entity registry. Escalation is a normal part of cross-subgraph migration — don't treat it as a failure mode.
